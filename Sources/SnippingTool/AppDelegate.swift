import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var controllers: [MainWindowController] = []
    private var statusItem: NSStatusItem?
    private var launchedAsLoginItem = false
    let settings = AppSettings.shared

    func applicationWillFinishLaunching(_ notification: Notification) {
        // 'oapp' event with 'prdt' = 'lgit' means "started as login item"
        if let event = NSAppleEventManager.shared().currentAppleEvent,
           event.eventID == AEEventID(0x6F61_7070),
           event.paramDescriptor(forKeyword: AEKeyword(0x7072_6474))?.enumCodeValue == OSType(0x6C67_6974) {
            launchedAsLoginItem = true
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if MainActor.assumeIsolated({ ScreenshotRenderer.runIfRequested() }) {
            NSApp.terminate(nil)
            return
        }
        settings.applyTheme()
        NSApp.mainMenu = MainMenu.build()
        setupStatusItem()
        HotKeyManager.shared.onPress = { [weak self] in self?.quickSnip() }
        settings.registerHotKey()
        if launchedAsLoginItem {
            NSApp.setActivationPolicy(.accessory)
        } else {
            showMainWindow()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !controllers.contains(where: { $0.window?.isVisible == true }) { showMainWindow() }
        return true
    }

    // MARK: Windows

    func showMainWindow() {
        (controllers.first ?? makeController()).present()
    }

    private func makeController() -> MainWindowController {
        let c = MainWindowController()
        c.onClose = { [weak self, weak c] in
            guard let self else { return }
            self.controllers.removeAll { $0 === c }
            if self.controllers.isEmpty { NSApp.setActivationPolicy(.accessory) }
        }
        if let last = controllers.last?.window {
            c.window?.setFrameTopLeftPoint(NSPoint(x: last.frame.minX + 28, y: last.frame.maxY - 28))
        }
        controllers.append(c)
        return c
    }

    func openEditor(with result: SnipResult) {
        let target: MainWindowController
        if settings.multipleWindows {
            target = controllers.first { !$0.model.hasImage } ?? makeController()
        } else {
            target = controllers.first ?? makeController()
        }
        target.model.load(result)
        target.present(fit: true)
    }

    /// Shortcut / menu bar snip: copy to clipboard, show the notification, give focus back.
    func quickSnip() {
        guard !SnipCoordinator.shared.isActive else { return }
        let front = NSWorkspace.shared.frontmostApplication
        let previous = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
        SnipCoordinator.shared.start(mode: settings.snipMode, delay: 0, hiding: []) { [weak self] result in
            if let previous {
                previous.activate()
            } else if let key = self?.controllers.first(where: { $0.window?.isVisible == true })?.window {
                key.makeKeyAndOrderFront(nil)
            }
            guard let self, let r = result else { return }
            Toast.show(result: r) { [weak self] in self?.openEditor(with: r) }
        }
    }

    // MARK: Menu bar item

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "scissors", accessibilityDescription: "Snipping Tool")
        let menu = NSMenu()
        menu.addItem(makeItem("Neuer Screenshot", #selector(menuNewSnip)))
        menu.addItem(makeItem("Textextraktor", #selector(menuTextExtractor)))
        menu.addItem(.separator())
        menu.addItem(makeItem("Snipping Tool öffnen", #selector(menuOpen)))
        menu.addItem(makeItem("Einstellungen …", #selector(menuSettings)))
        menu.addItem(.separator())
        menu.addItem(makeItem("Snipping Tool beenden", #selector(menuQuit)))
        item.menu = menu
        statusItem = item
    }

    private func makeItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func menuNewSnip() { quickSnip() }
    @objc private func menuTextExtractor() { TextExtractor.run() }
    @objc private func menuOpen() { showMainWindow() }
    @objc private func menuQuit() { NSApp.terminate(nil) }
    @objc private func menuSettings() {
        let c = controllers.first ?? makeController()
        c.model.showSettings = true
        c.present()
    }

    // Fallbacks when no window is key (responder chain ends at the app delegate).
    @objc func snipNew(_ sender: Any?) { quickSnip() }
    @objc func snipOpen(_ sender: Any?) {
        let c = controllers.first ?? makeController()
        c.present()
        c.model.openFile()
    }
    @objc func snipSettings(_ sender: Any?) { menuSettings() }
    @objc func snipTextExtractor(_ sender: Any?) { TextExtractor.run() }
}

enum MainMenu {
    static func build() -> NSMenu {
        let main = NSMenu()

        let app = NSMenu(title: "Snipping Tool")
        app.addItem(withTitle: "Über Snipping Tool", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Einstellungen …", action: Selector(("snipSettings:")), keyEquivalent: ",")
        app.addItem(.separator())
        app.addItem(withTitle: "Snipping Tool ausblenden", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let others = app.addItem(withTitle: "Andere ausblenden", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        others.keyEquivalentModifierMask = [.command, .option]
        app.addItem(.separator())
        app.addItem(withTitle: "Snipping Tool beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        add(app, to: main)

        let file = NSMenu(title: "Ablage")
        file.addItem(withTitle: "Neuer Screenshot", action: Selector(("snipNew:")), keyEquivalent: "n")
        let te = file.addItem(withTitle: "Textextraktor", action: Selector(("snipTextExtractor:")), keyEquivalent: "t")
        te.keyEquivalentModifierMask = [.command, .shift]
        file.addItem(withTitle: "Datei öffnen …", action: Selector(("snipOpen:")), keyEquivalent: "o")
        file.addItem(.separator())
        file.addItem(withTitle: "Speichern unter …", action: Selector(("snipSave:")), keyEquivalent: "s")
        file.addItem(withTitle: "Drucken …", action: Selector(("snipPrint:")), keyEquivalent: "p")
        file.addItem(.separator())
        file.addItem(withTitle: "Fenster schließen", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        add(file, to: main)

        let edit = NSMenu(title: "Bearbeiten")
        edit.addItem(withTitle: "Rückgängig machen", action: Selector(("snipUndo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Wiederherstellen", action: Selector(("snipRedo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        let redoY = edit.addItem(withTitle: "Wiederherstellen", action: Selector(("snipRedo:")), keyEquivalent: "y")
        redoY.isHidden = true
        redoY.allowsKeyEquivalentWhenHidden = true
        edit.addItem(.separator())
        edit.addItem(withTitle: "Kopieren", action: Selector(("snipCopy:")), keyEquivalent: "c")
        add(edit, to: main)

        let view = NSMenu(title: "Darstellung")
        view.addItem(withTitle: "Vergrößern", action: Selector(("snipZoomIn:")), keyEquivalent: "+")
        view.addItem(withTitle: "Verkleinern", action: Selector(("snipZoomOut:")), keyEquivalent: "-")
        view.addItem(withTitle: "Tatsächliche Größe", action: Selector(("snipActualSize:")), keyEquivalent: "0")
        view.addItem(withTitle: "An Fenstergröße anpassen", action: Selector(("snipFitWindow:")), keyEquivalent: "9")
        add(view, to: main)

        let window = NSMenu(title: "Fenster")
        window.addItem(withTitle: "Im Dock ablegen", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: "Zoomen", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        add(window, to: main)
        NSApp.windowsMenu = window

        return main
    }

    private static func add(_ menu: NSMenu, to main: NSMenu) {
        let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
        item.submenu = menu
        main.addItem(item)
    }
}
