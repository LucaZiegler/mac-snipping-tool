import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum Tool {
    case none, pen, highlighter, eraser, shape, text
}

enum DialogKind {
    case savePrompt
}

struct RulerState {
    var center: CGPoint = .zero
    var angle: CGFloat = 45

    var transform: CGAffineTransform {
        CGAffineTransform(translationX: center.x, y: center.y).rotated(by: angle * .pi / 180)
    }

    func toLocal(_ p: CGPoint) -> CGPoint { p.applying(transform.inverted()) }
    func toGlobal(_ p: CGPoint) -> CGPoint { p.applying(transform) }
}

/// State of one Snipping Tool window.
final class EditorModel: ObservableObject {
    let settings = AppSettings.shared

    @Published private(set) var state: EditorState?
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    private var undoStack: [EditorState] = []
    private var redoStack: [EditorState] = []

    @Published var tool: Tool = .pen {
        didSet {
            if tool != oldValue {
                canvasView?.commitTextEditing()
                canvasView?.toolChanged()
            }
        }
    }

    @Published var isCropping = false
    var cropRect: CGRect = .zero

    @Published var rulerVisible = false
    var ruler = RulerState()

    @Published var scan: TextScan?
    @Published var redactEmails = true
    @Published var redactPhones = true

    @Published var zoom: CGFloat = 1
    @Published var isDirty = false
    @Published var isZoomed = false
    @Published var showSettings = false
    @Published var flyout: FlyoutID?
    @Published var dialog: DialogKind?
    @Published var banner: String?

    private(set) lazy var flyoutPresenter = FlyoutPresenter(model: self)

    /// Mark being drawn right now (not published: redrawn directly by the canvas).
    var draft: Annotation?

    weak var window: NSWindow?
    weak var scrollView: NSScrollView?
    weak var canvasView: CanvasView?
    weak var shareAnchor: NSView?
    var onNewSnip: (() -> Void)?

    private var autoCopyWork: DispatchWorkItem?
    private var bannerWork: DispatchWorkItem?

    var hasImage: Bool { state != nil }
    var needsSavePrompt: Bool { settings.promptSave && isDirty && state != nil }

    // MARK: Document

    func load(_ result: SnipResult) {
        canvasView?.commitTextEditing()
        state = EditorState(image: result.image, scale: result.scale, items: [])
        undoStack = []
        redoStack = []
        updateUndo()
        isDirty = false
        isCropping = false
        scan = nil
        draft = nil
        flyout = nil
        showSettings = false
        rulerVisible = false
    }

    func requestNewSnip() {
        flyout = nil
        canvasView?.commitTextEditing()
        onNewSnip?()
    }

    func commit(_ newState: EditorState) {
        guard let current = state else { return }
        undoStack.append(current)
        if undoStack.count > 200 { undoStack.removeFirst() }
        redoStack.removeAll()
        state = newState
        isDirty = true
        updateUndo()
        scheduleAutoCopy()
    }

    func add(_ a: Annotation) {
        guard var s = state else { return }
        s.items.append(a)
        commit(s)
    }

    /// Live change during a gesture; `endLive(from:)` records it for undo.
    func setLive(_ s: EditorState) { state = s }

    func endLive(from pre: EditorState) {
        undoStack.append(pre)
        redoStack.removeAll()
        isDirty = true
        updateUndo()
        scheduleAutoCopy()
    }

    func undo() {
        canvasView?.commitTextEditing()
        guard let current = state, let previous = undoStack.popLast() else { return }
        redoStack.append(current)
        state = previous
        isDirty = true
        updateUndo()
        scheduleAutoCopy()
        afterImageChange(previous.size != current.size)
    }

    func redo() {
        guard let current = state, let next = redoStack.popLast() else { return }
        undoStack.append(current)
        state = next
        isDirty = true
        updateUndo()
        scheduleAutoCopy()
        afterImageChange(next.size != current.size)
    }

    private func afterImageChange(_ sizeChanged: Bool) {
        scan = nil
        if sizeChanged { DispatchQueue.main.async { self.fitToWindow() } }
    }

    private func updateUndo() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
    }

    func render() -> CGImage? {
        guard let s = state else { return nil }
        return Drawing.render(s)
    }

    func clearAllMarkups() {
        guard var s = state, !s.items.isEmpty else { return }
        s.items.removeAll()
        commit(s)
        showBanner("Alle Markups wurden erfolgreich gelöscht.")
    }

    // MARK: Clipboard, save, share, print

    private func scheduleAutoCopy() {
        guard settings.autoCopyChanges else { return }
        autoCopyWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let s = self.state, let img = self.render() else { return }
            ImageExport.copyToClipboard(img, scale: s.scale)
        }
        autoCopyWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    func copyImage() {
        canvasView?.commitTextEditing()
        guard let s = state, let img = render() else { return }
        ImageExport.copyToClipboard(img, scale: s.scale)
        showBanner("In Zwischenablage kopiert")
    }

    func copyCommand() {
        if let scan, !scan.selected.isEmpty {
            copyText(scan.selectedText)
        } else {
            copyImage()
        }
    }

    func saveAs(completion: ((Bool) -> Void)? = nil) {
        canvasView?.commitTextEditing()
        guard let img = render(), let window else { completion?(false); return }
        let panel = NSSavePanel()
        panel.title = "Speichern unter"
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = ImageExport.defaultFileName()
        panel.directoryURL = settings.saveFolderURL
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        let picker = FormatPicker(panel: panel)
        panel.accessoryView = picker.view
        panel.beginSheetModal(for: window) { [weak self] response in
            _ = picker
            guard response == .OK, let url = panel.url else { completion?(false); return }
            let jpeg = ["jpg", "jpeg"].contains(url.pathExtension.lowercased())
            let data = jpeg ? ImageExport.jpegData(img) : ImageExport.pngData(img)
            do {
                guard let data else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to: url)
                self?.isDirty = false
                self?.showBanner("Datei gespeichert")
                completion?(true)
            } catch {
                let alert = NSAlert()
                alert.messageText = "Dieses Bild konnte nicht gespeichert werden."
                alert.informativeText = error.localizedDescription
                alert.runModal()
                completion?(false)
            }
        }
    }

    func share() {
        canvasView?.commitTextEditing()
        guard let img = render(), let data = ImageExport.pngData(img) else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(ImageExport.defaultFileName())
        do { try data.write(to: url) } catch { return }
        let picker = NSSharingServicePicker(items: [url])
        if let anchor = shareAnchor {
            picker.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        } else if let content = window?.contentView {
            picker.show(relativeTo: CGRect(x: content.bounds.maxX - 150, y: content.bounds.maxY - 60, width: 1, height: 1),
                        of: content, preferredEdge: .minY)
        }
    }

    func printImage() {
        guard let img = render(), let s = state, let window else { return }
        let view = NSImageView(frame: CGRect(origin: .zero, size: s.size))
        view.image = NSImage(cgImage: img, size: s.size)
        view.imageScaling = .scaleProportionallyDown
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.horizontalPagination = .fit
        info.verticalPagination = .fit
        info.isHorizontallyCentered = true
        info.isVerticallyCentered = false
        NSPrintOperation(view: view, printInfo: info).runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }

    func openFile() {
        flyout = nil
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let img = ImageExport.loadImage(from: url) else { return }
            let scale = window.backingScaleFactor
            self?.load(SnipResult(image: img, scale: scale))
            (window.windowController as? MainWindowController)?.present(fit: true)
        }
    }

    func openScreenshotsFolder() {
        flyout = nil
        let url = settings.saveFolderURL
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        NSWorkspace.shared.open(url)
    }

    // MARK: Crop

    func beginCrop() {
        guard let s = state else { return }
        canvasView?.commitTextEditing()
        scan = nil
        flyout = nil
        cropRect = CGRect(origin: .zero, size: s.size)
        isCropping = true
        if let cv = canvasView {
            window?.makeFirstResponder(cv)
            cv.needsDisplay = true
        }
    }

    func applyCrop() {
        guard isCropping, let s = state else { return }
        isCropping = false
        let full = CGRect(origin: .zero, size: s.size)
        let r = cropRect.standardized.intersection(full)
        guard !r.isNull, r.width >= 1, r.height >= 1, r != full else { canvasView?.needsDisplay = true; return }
        let px = CGRect(x: r.minX * s.scale, y: r.minY * s.scale, width: r.width * s.scale, height: r.height * s.scale)
            .integral
            .intersection(CGRect(x: 0, y: 0, width: s.image.width, height: s.image.height))
        guard let img = s.image.cropping(to: px) else { return }
        let ox = px.minX / s.scale, oy = px.minY / s.scale
        commit(EditorState(image: img, scale: s.scale, items: s.items.map { $0.translated(dx: -ox, dy: -oy) }))
        DispatchQueue.main.async { self.fitToWindow() }
    }

    func cancelCrop() {
        isCropping = false
        canvasView?.needsDisplay = true
    }

    // MARK: Ruler

    func toggleRuler() {
        flyout = nil
        if !rulerVisible, let cv = canvasView {
            let v = cv.visibleRect
            ruler.center = CGPoint(x: v.midX, y: v.midY)
            ruler.angle = 45
        }
        rulerVisible.toggle()
    }

    // MARK: Zoom

    static let zoomSteps: [CGFloat] = [0.1, 0.25, 0.33, 0.5, 0.67, 0.75, 1, 1.25, 1.5, 2, 3, 4]

    func setZoom(_ z: CGFloat) {
        guard let sv = scrollView else { return }
        let clamped = min(max(z, 0.1), 4)
        let visible = sv.documentVisibleRect
        sv.setMagnification(clamped, centeredAt: CGPoint(x: visible.midX, y: visible.midY))
        zoom = sv.magnification
        canvasView?.needsDisplay = true
    }

    func zoomIn() { setZoom(Self.zoomSteps.first { $0 > zoom + 0.001 } ?? 4) }
    func zoomOut() { setZoom(Self.zoomSteps.last { $0 < zoom - 0.001 } ?? 0.1) }

    func fitToWindow() {
        guard let sv = scrollView, let s = state, s.size.width > 0, s.size.height > 0 else { return }
        let avail = sv.contentSize
        let m = min((avail.width - 48) / s.size.width, (avail.height - 48) / s.size.height, 1)
        sv.magnification = max(m, 0.1)
        zoom = sv.magnification
        canvasView?.needsDisplay = true
    }

    // MARK: Text actions

    func toggleTextScan() {
        flyout = nil
        canvasView?.commitTextEditing()
        if scan != nil { scan = nil; return }
        guard let s = state else { return }
        isCropping = false
        scan = TextScan(status: .scanning)
        TextRecognizer.recognize(s.image, scale: s.scale) { [weak self] lines in
            guard let self, self.scan != nil else { return }
            self.scan = TextScan(status: lines.isEmpty ? .empty : .done, lines: lines)
        }
    }

    func copyText(_ text: String) {
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showBanner("Text kopiert")
    }

    func copyAllText() { copyText(scan?.allText ?? "") }

    func quickRedact() {
        guard let scan, var s = state else { return }
        var rects: [CGRect] = []
        var mails = 0, phones = 0
        if redactEmails {
            let r = TextRecognizer.matches(TextRecognizer.emailRegex, in: scan.lines)
            mails = r.count
            rects += r
        }
        if redactPhones {
            let r = TextRecognizer.matches(TextRecognizer.phoneRegex, in: scan.lines)
            phones = r.count
            rects += r
        }
        guard !rects.isEmpty else { showBanner("Es war kein Text zum schnellen Bearbeiten vorhanden"); return }
        s.items += rects.map { Annotation(kind: .redact(rect: $0)) }
        commit(s)
        if mails > 0 && phones > 0 {
            showBanner("\(phones) Telefonnummern und \(mails) E-Mails bearbeitet.")
        } else if mails > 0 {
            showBanner("\(mails) E-Mails bearbeitet.")
        } else {
            showBanner("\(phones) Telefonnummern bearbeitet.")
        }
    }

    var hasRedactions: Bool { state?.items.contains { $0.isRedaction } ?? false }

    func removeAllRedactions() {
        guard var s = state, hasRedactions else { return }
        s.items.removeAll { $0.isRedaction }
        commit(s)
        showBanner("Alle Bearbeitungen entfernt.")
    }

    // MARK: Misc

    func toggleFlyout(_ id: FlyoutID) {
        flyout = flyout == id ? nil : id
    }

    func handleEscape() {
        if flyout != nil { flyout = nil }
        else if dialog != nil { dialog = nil }
        else if isCropping { cancelCrop() }
        else if scan != nil { scan = nil }
        else if showSettings { showSettings = false }
    }

    func showBanner(_ text: String) {
        bannerWork?.cancel()
        withAnimation(.easeOut(duration: 0.15)) { banner = text }
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeIn(duration: 0.2)) { self?.banner = nil }
        }
        bannerWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: work)
    }
}

/// "Dateityp" popup in the save panel (PNG / JPEG).
final class FormatPicker: NSObject {
    let view: NSView
    private let popup: NSPopUpButton
    private weak var panel: NSSavePanel?

    init(panel: NSSavePanel) {
        self.panel = panel
        popup = NSPopUpButton(frame: .zero, pullsDown: false)
        popup.addItems(withTitles: ["PNG-Datei (*.png)", "JPEG-Datei (*.jpg)"])
        let label = NSTextField(labelWithString: "Dateityp:")
        let stack = NSStackView(views: [label, popup])
        stack.orientation = .horizontal
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        view = stack
        super.init()
        popup.target = self
        popup.action = #selector(changed)
    }

    @objc private func changed() {
        guard let panel else { return }
        let jpeg = popup.indexOfSelectedItem == 1
        panel.allowedContentTypes = [jpeg ? .jpeg : .png]
        let base = (panel.nameFieldStringValue as NSString).deletingPathExtension
        panel.nameFieldStringValue = base + (jpeg ? ".jpg" : ".png")
    }
}
