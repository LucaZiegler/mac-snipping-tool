import AppKit
import ScreenCaptureKit

/// A frozen picture of one display, taken before the overlay appears.
struct FrozenScreen {
    let screen: NSScreen
    let image: CGImage
    /// Pixels per point of the frozen image.
    var scale: CGFloat { CGFloat(image.width) / screen.frame.width }
}

/// Frame of an on-screen window in global CoreGraphics coordinates (top-left origin).
struct WindowInfo {
    let frame: CGRect
}

/// Result of a snip: pixels plus the point scale they were captured at.
struct SnipResult {
    var image: CGImage
    var scale: CGFloat
    var savedURL: URL?
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
}

enum ScreenCapture {
    static var hasPermission: Bool { CGPreflightScreenCaptureAccess() }

    @discardableResult
    static func requestPermission() -> Bool { CGRequestScreenCaptureAccess() }

    static func captureScreens() async throws -> [FrozenScreen] {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        var result: [FrozenScreen] = []
        for screen in NSScreen.screens {
            guard let display = content.displays.first(where: { $0.displayID == screen.displayID }) else { continue }
            let filter = SCContentFilter(display: display, excludingApplications: [], exceptingWindows: [])
            let config = SCStreamConfiguration()
            let scale = screen.backingScaleFactor
            config.width = Int((screen.frame.width * scale).rounded())
            config.height = Int((screen.frame.height * scale).rounded())
            config.showsCursor = false
            config.captureResolution = .best
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            result.append(FrozenScreen(screen: screen, image: image))
        }
        return result
    }

    /// Normal application windows, front to back.
    static func onScreenWindows() -> [WindowInfo] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]] else { return [] }
        let pid = ProcessInfo.processInfo.processIdentifier
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  (info[kCGWindowOwnerPID as String] as? Int32) != pid,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds),
                  rect.width > 40, rect.height > 40 else { return nil }
            if let alpha = info[kCGWindowAlpha as String] as? Double, alpha <= 0.01 { return nil }
            return WindowInfo(frame: rect)
        }
    }
}

enum PermissionPrompt {
    static func show(error: Error? = nil) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Bildschirmaufnahme ist blockiert"
        var text = "Erlauben Sie „Snipping Tool“ unter Systemeinstellungen › Datenschutz & Sicherheit › "
            + "Bildschirm- & Systemaudioaufnahme. Starten Sie die App danach neu."
        if let error { text += "\n\n(\(error.localizedDescription))" }
        alert.informativeText = text
        alert.addButton(withTitle: "Einstellungen öffnen")
        alert.addButton(withTitle: "Abbrechen")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
}
