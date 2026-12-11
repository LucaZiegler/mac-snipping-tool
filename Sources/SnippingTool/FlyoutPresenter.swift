import AppKit
import SwiftUI

/// Borderless child window for a flyout, so it can reach past the edges of the main window
/// (like a WinUI popup with ShouldConstrainToRootBounds = false).
final class FlyoutWindow: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class FlyoutPresenter {
    /// Room around the panel for its drop shadow.
    private static let shadowPad: CGFloat = 20

    private weak var model: EditorModel?
    private var panel: FlyoutWindow?
    private var shownID: FlyoutID?
    private var pinnedTop: CGFloat = 0
    private var pinnedEdge: (x: CGFloat, trailing: Bool) = (0, false)
    private var opensUp = false
    private var lastWidth: CGFloat = 0
    private var monitors: [Any] = []
    private var observers: [NSObjectProtocol] = []

    init(model: EditorModel) {
        self.model = model
    }

    deinit { close(updateModel: false) }

    /// `anchor` is the button frame in the window's content coordinates (top-left origin).
    func sync(id: FlyoutID?, anchor: CGRect?) {
        guard let id, let anchor, let model, let window = model.window, window.isVisible else {
            close(updateModel: false)
            return
        }
        if shownID != id || panel == nil {
            close(updateModel: false)
            open(id: id, model: model, parent: window)
        }
        place(anchor: anchor, parent: window)
    }

    private func open(id: FlyoutID, model: EditorModel, parent: NSWindow) {
        let content = FlyoutPanel { FlyoutContent(id: id, model: model) }
            .fixedSize()
            .padding(Self.shadowPad)
        let controller = NSHostingController(rootView: content)
        controller.sizingOptions = [.preferredContentSize]

        let p = FlyoutWindow(contentRect: NSRect(origin: .zero, size: controller.view.fittingSize),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.becomesKeyOnlyIfNeeded = true
        p.animationBehavior = .none
        p.appearance = parent.effectiveAppearance
        p.contentViewController = controller
        p.setContentSize(controller.view.fittingSize)
        parent.addChildWindow(p, ordered: .above)
        panel = p
        shownID = id
        opensUp = id == .redact

        p.alphaValue = 0
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            p.animator().alphaValue = 1
        }

        // Content can change size (e.g. the fill row of the shapes flyout): keep the edge next to the button pinned.
        observers.append(NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: p, queue: .main) { [weak self] _ in
            self?.repin()
        })

        // Light dismiss: clicks elsewhere, Esc, app switch.
        if let m = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown], handler: { [weak self] event in
            guard let self, let panel = self.panel else { return event }
            if event.window === panel { return event }
            let swallow = event.window === parent
            self.close(updateModel: true)
            return swallow ? nil : event
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            guard event.keyCode == 53 else { return event }
            self?.close(updateModel: true)
            return nil
        }) { monitors.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            self?.close(updateModel: true)
        }) { monitors.append(m) }
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.close(updateModel: true)
        })
        observers.append(NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: parent, queue: .main) { [weak self] _ in
            self?.close(updateModel: true)
        })
    }

    private func place(anchor: CGRect, parent: NSWindow) {
        guard let panel, let content = parent.contentView else { return }
        let size = panel.frame.size
        lastWidth = size.width
        let pad = Self.shadowPad
        let inWindow = NSRect(x: anchor.minX, y: content.bounds.height - anchor.maxY, width: anchor.width, height: anchor.height)
        let a = parent.convertToScreen(content.convert(inWindow, to: nil))
        let screen = parent.screen ?? NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame

        // Horizontal: start at the button, or end at it when it sits on the right side of the window.
        let trailing = anchor.midX > content.bounds.width * 0.6
        var x = trailing ? a.maxX - size.width + pad : a.minX - pad
        x = min(max(x, vf.minX - pad), vf.maxX - size.width + pad)

        // Vertical: below the button, flipped above when there is no room (and the other way round).
        let gap: CGFloat = 4
        let body = size.height - 2 * pad
        var up = opensUp
        if !up && a.minY - gap - body < vf.minY && a.maxY + gap + body <= vf.maxY { up = true }
        if up && a.maxY + gap + body > vf.maxY && a.minY - gap - body >= vf.minY { up = false }
        pinnedEdge = (x, trailing)
        opensUp = up
        var frame = NSRect(x: x, y: 0, width: size.width, height: size.height)
        if up {
            frame.origin.y = a.maxY + gap - pad
        } else {
            frame.origin.y = a.minY - gap + pad - size.height
        }
        frame.origin.y = min(max(frame.origin.y, vf.minY - pad), vf.maxY - size.height + pad)
        pinnedTop = frame.maxY
        panel.setFrame(frame, display: true)
    }

    /// Called after the panel resized itself to new content: keep the edge next to the button in place.
    private var repinning = false
    private func repin() {
        guard let panel, !repinning else { return }
        repinning = true
        defer { repinning = false }
        var frame = panel.frame
        if !opensUp { frame.origin.y = pinnedTop - frame.height }
        if pinnedEdge.trailing { frame.origin.x = pinnedEdge.x + (lastWidth - frame.width) }
        panel.setFrameOrigin(frame.origin)
        pinnedEdge.x = frame.origin.x
        lastWidth = frame.width
        if opensUp { pinnedTop = frame.maxY }
    }

    func close(updateModel: Bool) {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors.removeAll()
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        if let panel {
            panel.parent?.removeChildWindow(panel)
            panel.orderOut(nil)
        }
        panel = nil
        shownID = nil
        if updateModel, let model, model.flyout != nil {
            DispatchQueue.main.async { model.flyout = nil }
        }
    }
}
