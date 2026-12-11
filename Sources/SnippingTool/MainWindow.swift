import AppKit
import SwiftUI
import Combine

/// Window with the Windows-style title bar drawn by SwiftUI; menu commands land here.
final class MainWindow: NSWindow {
    weak var model: EditorModel?

    @objc func snipNew(_ sender: Any?) { model?.requestNewSnip() }
    @objc func snipOpen(_ sender: Any?) { model?.openFile() }
    @objc func snipSave(_ sender: Any?) { model?.saveAs() }
    @objc func snipPrint(_ sender: Any?) { model?.printImage() }
    @objc func snipUndo(_ sender: Any?) { model?.undo() }
    @objc func snipRedo(_ sender: Any?) { model?.redo() }
    @objc func snipCopy(_ sender: Any?) { model?.copyCommand() }
    @objc func snipZoomIn(_ sender: Any?) { model?.zoomIn() }
    @objc func snipZoomOut(_ sender: Any?) { model?.zoomOut() }
    @objc func snipActualSize(_ sender: Any?) { model?.setZoom(1) }
    @objc func snipFitWindow(_ sender: Any?) { model?.fitToWindow() }
    @objc func snipSettings(_ sender: Any?) { model?.showSettings = true }
    @objc func snipTextExtractor(_ sender: Any?) { TextExtractor.run() }

    override func cancelOperation(_ sender: Any?) { model?.handleEscape() }

    override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        guard let model else { return super.validateMenuItem(item) }
        switch item.action {
        case #selector(snipUndo(_:)): return model.canUndo
        case #selector(snipRedo(_:)): return model.canRedo
        case #selector(snipSave(_:)), #selector(snipPrint(_:)), #selector(snipCopy(_:)),
             #selector(snipZoomIn(_:)), #selector(snipZoomOut(_:)), #selector(snipActualSize(_:)), #selector(snipFitWindow(_:)):
            return model.hasImage
        default:
            return super.validateMenuItem(item)
        }
    }
}

final class MainWindowController: NSWindowController, NSWindowDelegate {
    let model = EditorModel()
    var onClose: (() -> Void)?
    private var bag = Set<AnyCancellable>()
    private var frameBeforeSettings: NSRect?

    init() {
        let win = MainWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 220),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.title = "Snipping Tool"
        win.isReleasedWhenClosed = false
        win.minSize = NSSize(width: 620, height: 200)
        win.tabbingMode = .disallowed
        for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            win.standardWindowButton(b)?.isHidden = true
        }
        let host = NSHostingView(rootView: MainView(model: model))
        host.sizingOptions = []
        win.contentView = host
        super.init(window: win)
        win.delegate = self
        win.model = model
        model.window = win
        model.onNewSnip = { [weak self] in self?.newSnip() }
        model.$showSettings.dropFirst().removeDuplicates().sink { [weak self] show in
            DispatchQueue.main.async { self?.settingsToggled(show) }
        }.store(in: &bag)
        hideTitlebar()
        win.center()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// The SwiftUI command row is the title bar; the system one would swallow clicks.
    private func hideTitlebar() {
        window?.standardWindowButton(.closeButton)?.superview?.superview?.isHidden = true
    }

    func present(fit: Bool = false) {
        NSApp.setActivationPolicy(.regular)
        if fit, let s = model.state { fitWindow(to: s.size) }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        hideTitlebar()
        if fit { DispatchQueue.main.async { self.model.fitToWindow() } }
    }

    func newSnip() {
        guard !SnipCoordinator.shared.isActive else { return }
        let delegate = NSApp.delegate as? AppDelegate
        let toHide = delegate?.controllers.compactMap { $0.window }.filter { $0.isVisible } ?? []
        let settings = AppSettings.shared
        SnipCoordinator.shared.start(mode: settings.snipMode, delay: settings.delay.rawValue, hiding: toHide) { [weak self] result in
            guard let self else { return }
            guard let r = result else {
                self.window?.makeKeyAndOrderFront(nil)
                return
            }
            if settings.multipleWindows, self.model.hasImage {
                delegate?.openEditor(with: r)
            } else {
                self.model.load(r)
                self.present(fit: true)
            }
        }
    }

    func fitWindow(to size: CGSize) {
        guard let win = window, let screen = win.screen ?? NSScreen.main else { return }
        let vf = screen.visibleFrame
        let chrome: CGFloat = 48 + (win.frame.width >= 1060 ? 0 : 44)
        var w = max(size.width + 64, 760)
        var h = max(size.height + chrome + 64, 420)
        w = min(w, vf.width * 0.92)
        h = min(h, vf.height * 0.92)
        var frame = win.frame
        let top = win.isVisible ? frame.maxY : vf.maxY - (vf.height - h) / 2
        frame.size = CGSize(width: w, height: h)
        frame.origin.y = top - h
        if !win.isVisible { frame.origin.x = vf.midX - w / 2 }
        if frame.maxX > vf.maxX { frame.origin.x = vf.maxX - w }
        if frame.minX < vf.minX { frame.origin.x = vf.minX }
        if frame.minY < vf.minY { frame.origin.y = vf.minY }
        if frame.maxY > vf.maxY { frame.origin.y = vf.maxY - h }
        win.setFrame(frame, display: true, animate: false)
    }

    private func settingsToggled(_ show: Bool) {
        guard let win = window else { return }
        if show {
            if win.frame.width < 760 || win.frame.height < 640 {
                frameBeforeSettings = win.frame
                var f = win.frame
                let top = f.maxY
                f.size = CGSize(width: max(f.width, 860), height: max(f.height, 700))
                f.origin.y = top - f.height
                if let vf = win.screen?.visibleFrame {
                    f.size.height = min(f.height, vf.height)
                    if f.minY < vf.minY { f.origin.y = vf.minY }
                    if f.maxX > vf.maxX { f.origin.x = max(vf.minX, vf.maxX - f.width) }
                }
                win.setFrame(f, display: true, animate: true)
            }
        } else if let old = frameBeforeSettings {
            frameBeforeSettings = nil
            win.setFrame(old, display: true, animate: true)
        }
    }

    // MARK: NSWindowDelegate

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if model.needsSavePrompt {
            model.flyout = nil
            model.dialog = .savePrompt
            return false
        }
        return true
    }

    func windowWillClose(_ notification: Notification) { onClose?() }

    func windowDidResize(_ notification: Notification) {
        model.isZoomed = window?.isZoomed ?? false
    }

    func windowDidBecomeKey(_ notification: Notification) { hideTitlebar() }
    func windowDidExitFullScreen(_ notification: Notification) { hideTitlebar() }
}
