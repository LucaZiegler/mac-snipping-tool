import AppKit
import SwiftUI
import Combine

enum SnipPurpose {
    case screenshot
    case textExtractor
}

final class OverlayState: ObservableObject {
    @Published var mode: SnipMode
    let purpose: SnipPurpose
    var onCancel: () -> Void = {}

    init(mode: SnipMode, purpose: SnipPurpose) {
        self.mode = purpose == .textExtractor ? .rectangle : mode
        self.purpose = purpose
    }
}

/// Runs one snip: freeze the screens, show the dimmed overlay, return the cut-out.
final class SnipCoordinator {
    static let shared = SnipCoordinator()

    private(set) var isActive = false
    private var overlays: [OverlayWindow] = []
    private var completion: ((SnipResult?) -> Void)?
    private var hidden: [NSWindow] = []
    private var purpose: SnipPurpose = .screenshot

    func start(mode: SnipMode, delay: Int, hiding windows: [NSWindow], purpose: SnipPurpose = .screenshot,
               completion: @escaping (SnipResult?) -> Void) {
        guard !isActive else { return }
        guard ScreenCapture.hasPermission else {
            ScreenCapture.requestPermission()
            PermissionPrompt.show()
            completion(nil)
            return
        }
        isActive = true
        self.purpose = purpose
        self.completion = completion
        Toast.dismiss(animated: false)
        hidden = windows
        windows.forEach { $0.orderOut(nil) }
        let wait = Double(delay) + (windows.isEmpty ? 0.05 : 0.25)
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
            Task { @MainActor in await self?.freeze(mode: mode) }
        }
    }

    @MainActor
    private func freeze(mode: SnipMode) async {
        let windowList = ScreenCapture.onScreenWindows()
        do {
            let frozen = try await ScreenCapture.captureScreens()
            guard !frozen.isEmpty else { finish(nil); return }
            let state = OverlayState(mode: mode, purpose: purpose)
            state.onCancel = { [weak self] in self?.finish(nil) }
            let mouse = NSEvent.mouseLocation
            let toolbarIndex = frozen.firstIndex { $0.screen.frame.contains(mouse) } ?? 0
            for (i, f) in frozen.enumerated() {
                let w = OverlayWindow(frozen: f, windows: windowList, state: state, showToolbar: i == toolbarIndex) { [weak self] result, flashRect in
                    if let flashRect { Flash.show(at: flashRect) }
                    self?.finish(result)
                }
                overlays.append(w)
            }
            NSApp.activate(ignoringOtherApps: true)
            for w in overlays { w.orderFrontRegardless() }
            let main = overlays[toolbarIndex]
            main.makeKeyAndOrderFront(nil)
            main.makeFirstResponder(main.contentView)
        } catch {
            finish(nil)
            PermissionPrompt.show(error: error)
        }
    }

    func finish(_ result: SnipResult?) {
        guard isActive else { return }
        for w in overlays { w.orderOut(nil) }
        overlays.removeAll()
        isActive = false
        for w in hidden { w.orderFront(nil) }
        hidden = []
        var output = result
        if let r = result, purpose == .screenshot { output = SnipProcessor.process(r) }
        let cb = completion
        completion = nil
        cb?(output)
    }
}

// MARK: - Overlay window

final class OverlayWindow: NSWindow {
    init(frozen: FrozenScreen, windows: [WindowInfo], state: OverlayState, showToolbar: Bool,
         onFinish: @escaping (SnipResult?, CGRect?) -> Void) {
        super.init(contentRect: frozen.screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        setFrame(frozen.screen.frame, display: false)
        level = .screenSaver
        isOpaque = true
        backgroundColor = .black
        hasShadow = false
        acceptsMouseMovedEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let view = OverlayView(frozen: frozen, windows: windows, state: state, onFinish: onFinish)
        contentView = view
        if showToolbar { view.installToolbar() }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class OverlayView: NSView {
    private let frozen: FrozenScreen
    private let windowRects: [CGRect]
    private let state: OverlayState
    private let onFinish: (SnipResult?, CGRect?) -> Void

    private var dragStart: CGPoint?
    private var selection: CGRect?
    private var hoverRect: CGRect?
    private var freePath: [CGPoint] = []
    private var toolbarHost: NSView?
    private var bag = Set<AnyCancellable>()

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(frozen: FrozenScreen, windows: [WindowInfo], state: OverlayState,
         onFinish: @escaping (SnipResult?, CGRect?) -> Void) {
        self.frozen = frozen
        self.state = state
        self.onFinish = onFinish
        let sf = frozen.screen.frame
        let primaryHeight = NSScreen.screens.first?.frame.height ?? sf.height
        let cgTop = primaryHeight - sf.maxY
        let bounds = CGRect(origin: .zero, size: sf.size)
        windowRects = windows.compactMap { w in
            let local = CGRect(x: w.frame.minX - sf.minX, y: w.frame.minY - cgTop,
                               width: w.frame.width, height: w.frame.height).intersection(bounds)
            return local.isNull || local.width < 20 || local.height < 20 ? nil : local
        }
        super.init(frame: bounds)
        state.$mode.dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async {
                self?.reset()
                self?.updateHover()
            }
        }.store(in: &bag)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect, .cursorUpdate],
                                       owner: self, userInfo: nil))
        updateHover()
    }

    func installToolbar() {
        let host = NSHostingView(rootView: OverlayToolbar(state: state))
        let size = host.fittingSize
        let top = max(16, frozen.screen.safeAreaInsets.top + 8) - 20
        host.frame = CGRect(x: (bounds.width - size.width) / 2, y: top, width: size.width, height: size.height)
        addSubview(host)
        toolbarHost = host
        host.alphaValue = 0
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.167
            host.animator().alphaValue = 1
        }
    }

    private var scale: CGFloat { frozen.scale }

    private func reset() {
        dragStart = nil
        selection = nil
        freePath = []
        toolbarHost?.isHidden = false
        needsDisplay = true
    }

    private func location(_ e: NSEvent) -> CGPoint {
        let p = convert(e.locationInWindow, from: nil)
        return CGPoint(x: min(max(p.x, 0), bounds.width), y: min(max(p.y, 0), bounds.height))
    }

    private func updateHover(_ point: CGPoint? = nil) {
        let p: CGPoint
        if let point { p = point } else {
            guard let window else { return }
            p = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        }
        switch state.mode {
        case .window:
            hoverRect = windowRects.first { $0.contains(p) }
        case .fullscreen:
            hoverRect = bounds.contains(p) ? bounds : nil
        default:
            hoverRect = nil
        }
        needsDisplay = true
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.interpolationQuality = .none
        Drawing.drawImage(frozen.image, in: bounds, ctx: ctx)

        let dim = NSColor.black.withAlphaComponent(0.42).cgColor
        ctx.saveGState()
        ctx.addRect(bounds)
        var outline: CGPath?
        switch state.mode {
        case .rectangle:
            if let s = selection, s.width > 0, s.height > 0 {
                ctx.addRect(s)
                outline = CGPath(rect: s, transform: nil)
            }
        case .window, .fullscreen:
            if let r = hoverRect {
                ctx.addRect(r)
                outline = CGPath(rect: r, transform: nil)
            }
        case .freeform:
            if freePath.count > 2 {
                let path = CGMutablePath()
                path.addLines(between: freePath)
                path.closeSubpath()
                ctx.addPath(path)
                outline = path
            }
        }
        ctx.setFillColor(dim)
        ctx.fillPath(using: .evenOdd)
        ctx.restoreGState()

        if let outline, state.mode != .fullscreen {
            ctx.saveGState()
            ctx.addPath(outline)
            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor)
            ctx.setLineWidth(state.mode == .freeform ? 2 : 1)
            ctx.strokePath()
            ctx.restoreGState()
        }

        if state.mode == .rectangle, let s = selection, s.width > 1, s.height > 1 {
            drawSizeLabel(for: s)
        }
    }

    private func drawSizeLabel(for s: CGRect) {
        let text = "\(Int((s.width * scale).rounded())) x \(Int((s.height * scale).rounded()))"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .regular),
            .foregroundColor: NSColor.white,
        ]
        let size = (text as NSString).size(withAttributes: attrs)
        var box = CGRect(x: s.maxX - size.width - 16, y: s.maxY + 8, width: size.width + 16, height: size.height + 8)
        if box.maxY > bounds.height - 4 { box.origin.y = s.maxY - box.height - 8 }
        if box.minX < 4 { box.origin.x = 4 }
        let path = NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4)
        NSColor(white: 0.12, alpha: 0.88).setFill()
        path.fill()
        (text as NSString).draw(at: CGPoint(x: box.minX + 8, y: box.minY + 4), withAttributes: attrs)
    }

    // MARK: Mouse & keys

    override func cursorUpdate(with event: NSEvent) { setCursor(for: convert(event.locationInWindow, from: nil)) }

    private func setCursor(for p: CGPoint) {
        if let tb = toolbarHost, !tb.isHidden, tb.frame.contains(p) {
            NSCursor.arrow.set()
        } else {
            NSCursor.crosshair.set()
        }
    }

    override func mouseMoved(with event: NSEvent) {
        let p = location(event)
        setCursor(for: p)
        if state.mode == .window || state.mode == .fullscreen { updateHover(p) }
    }

    override func mouseDown(with event: NSEvent) {
        let p = location(event)
        switch state.mode {
        case .rectangle:
            dragStart = p
            selection = CGRect(origin: p, size: .zero)
        case .freeform:
            freePath = [p]
        case .window:
            updateHover(p)
            if let r = hoverRect { finishRect(r) }
        case .fullscreen:
            finishRect(bounds)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let p = location(event)
        switch state.mode {
        case .rectangle:
            guard let s = dragStart else { return }
            selection = CGRect(x: min(s.x, p.x), y: min(s.y, p.y), width: abs(p.x - s.x), height: abs(p.y - s.y))
            toolbarHost?.isHidden = true
        case .freeform:
            if let last = freePath.last, hypot(last.x - p.x, last.y - p.y) > 1.5 { freePath.append(p) }
            toolbarHost?.isHidden = true
        default:
            break
        }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        switch state.mode {
        case .rectangle:
            if let s = selection, s.width >= 3, s.height >= 3 { finishRect(s) } else { reset() }
        case .freeform:
            let path = CGMutablePath()
            path.addLines(between: freePath)
            path.closeSubpath()
            let box = path.boundingBox.intersection(bounds)
            if freePath.count > 3, box.width >= 3, box.height >= 3 { finishFreeform(path, box: box) } else { reset() }
        default:
            break
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        if selection != nil || !freePath.isEmpty { reset() } else { state.onCancel() }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { state.onCancel() } else { super.keyDown(with: event) }
    }

    override func cancelOperation(_ sender: Any?) { state.onCancel() }

    // MARK: Cut out

    private func screenRect(_ local: CGRect) -> CGRect {
        let sf = frozen.screen.frame
        return CGRect(x: sf.minX + local.minX, y: sf.maxY - local.maxY, width: local.width, height: local.height)
    }

    private func finishRect(_ r: CGRect) {
        let px = CGRect(x: r.minX * scale, y: r.minY * scale, width: r.width * scale, height: r.height * scale)
            .integral
            .intersection(CGRect(x: 0, y: 0, width: frozen.image.width, height: frozen.image.height))
        guard let img = frozen.image.cropping(to: px) else { onFinish(nil, nil); return }
        onFinish(SnipResult(image: img, scale: scale), screenRect(r))
    }

    private func finishFreeform(_ path: CGPath, box: CGRect) {
        let px = CGRect(x: box.minX * scale, y: box.minY * scale, width: box.width * scale, height: box.height * scale)
            .integral
            .intersection(CGRect(x: 0, y: 0, width: frozen.image.width, height: frozen.image.height))
        guard let sub = frozen.image.cropping(to: px) else { onFinish(nil, nil); return }
        let w = Int(px.width), h = Int(px.height)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { onFinish(nil, nil); return }
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        var t = CGAffineTransform(a: scale, b: 0, c: 0, d: -scale, tx: -px.minX, ty: CGFloat(h) + px.minY)
        if let clip = path.copy(using: &t) {
            ctx.addPath(clip)
            ctx.clip()
        }
        ctx.draw(sub, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let out = ctx.makeImage() else { onFinish(nil, nil); return }
        onFinish(SnipResult(image: out, scale: scale), screenRect(box))
    }
}

// MARK: - Toolbar on the overlay

struct OverlayToolbar: View {
    @ObservedObject var state: OverlayState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        HStack(spacing: 2) {
            if state.purpose == .textExtractor {
                Image(systemName: "text.viewfinder").font(.system(size: 15)).frame(width: 36, height: 36)
                Text("Einen Bereich zeichnen, um Text zu kopieren")
                    .font(.system(size: 13))
                    .padding(.trailing, 8)
            } else {
                CaptureKindToggle()
                ToolSeparator()
                ForEach(SnipMode.allCases) { mode in
                    Button { state.mode = mode } label: {
                        Image(systemName: mode.symbol).font(.system(size: 15))
                    }
                    .buttonStyle(SubtleButtonStyle(selected: state.mode == mode, indicator: true, width: 40, height: 36))
                    .help(mode.title)
                }
            }
            ToolSeparator()
            Button { state.onCancel() } label: {
                Image(systemName: "xmark").font(.system(size: 13))
            }
            .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
            .help("Schließen (ESC)")
        }
        .foregroundStyle(p.text)
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 8).fill(p.flyout))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(p.flyoutStroke))
        .shadow(color: .black.opacity(0.25), radius: 14, x: 0, y: 6)
        .padding(20)
    }
}

/// Screenshot / recording switch (recording is not available yet).
struct CaptureKindToggle: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        HStack(spacing: 0) {
            Image(systemName: "camera")
                .font(.system(size: 13))
                .foregroundStyle(p.onAccent)
                .frame(width: 30, height: 24)
                .background(Capsule().fill(p.accent))
                .help("Screenshot")
            Image(systemName: "video")
                .font(.system(size: 13))
                .foregroundStyle(p.textDisabled)
                .frame(width: 30, height: 24)
                .help("Bildschirmaufzeichnung (noch nicht verfügbar)")
        }
        .padding(2)
        .background(Capsule().fill(p.subtleHover))
        .overlay(Capsule().strokeBorder(p.controlStroke))
        .padding(.horizontal, 4)
    }
}

/// Short white flash over the captured area, like Windows does after a snip.
enum Flash {
    private static var window: NSWindow?

    static func show(at rect: CGRect) {
        let w = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
        w.level = .screenSaver
        w.isOpaque = false
        w.backgroundColor = NSColor.white.withAlphaComponent(0.55)
        w.ignoresMouseEvents = true
        w.hasShadow = false
        w.isReleasedWhenClosed = false
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        w.orderFrontRegardless()
        window = w
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            w.animator().alphaValue = 0
        }, completionHandler: {
            w.orderOut(nil)
            if window === w { window = nil }
        })
    }
}
