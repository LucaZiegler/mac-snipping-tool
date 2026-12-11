import AppKit
import SwiftUI
import Carbon.HIToolbox
import ServiceManagement

enum SnipMode: String, CaseIterable, Identifiable {
    case rectangle, window, fullscreen, freeform

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rectangle: return "Rechteck"
        case .window: return "Fenster"
        case .fullscreen: return "Vollbild"
        case .freeform: return "Freihandform"
        }
    }

    var symbol: String {
        switch self {
        case .rectangle: return "rectangle.dashed"
        case .window: return "macwindow"
        case .fullscreen: return "display"
        case .freeform: return "lasso"
        }
    }
}

enum SnipDelay: Int, CaseIterable, Identifiable {
    case none = 0, three = 3, five = 5, ten = 10

    var id: Int { rawValue }

    var title: String {
        self == .none ? "Keine Verzögerung" : "\(rawValue) Sekunden Verzögerung"
    }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case light, dark, system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Hell"
        case .dark: return "Dunkel"
        case .system: return "Systemeinstellung verwenden"
        }
    }
}

struct HotKeyOption: Identifiable, Equatable {
    let id: String
    let keyCode: Int
    let modifiers: Int
    /// Text for the settings combo box.
    let label: String
    /// Text for the landing-page tip ("Drücken Sie … , um …").
    let spoken: String

    static let all: [HotKeyOption] = [
        HotKeyOption(id: "ctrl-shift-s", keyCode: kVK_ANSI_S, modifiers: controlKey | shiftKey,
                     label: "⌃ ⇧ S  (Control + Umschalt + S)", spoken: "Control + Umschalt + S"),
        HotKeyOption(id: "cmd-shift-s", keyCode: kVK_ANSI_S, modifiers: cmdKey | shiftKey,
                     label: "⌘ ⇧ S  (Befehl + Umschalt + S)", spoken: "Befehl + Umschalt + S"),
        HotKeyOption(id: "opt-shift-s", keyCode: kVK_ANSI_S, modifiers: optionKey | shiftKey,
                     label: "⌥ ⇧ S  (Option + Umschalt + S)", spoken: "Option + Umschalt + S"),
        HotKeyOption(id: "cmd-shift-4", keyCode: kVK_ANSI_4, modifiers: cmdKey | shiftKey,
                     label: "⌘ ⇧ 4  (Befehl + Umschalt + 4)", spoken: "Befehl + Umschalt + 4"),
        HotKeyOption(id: "cmd-shift-5", keyCode: kVK_ANSI_5, modifiers: cmdKey | shiftKey,
                     label: "⌘ ⇧ 5  (Befehl + Umschalt + 5)", spoken: "Befehl + Umschalt + 5"),
        HotKeyOption(id: "f13", keyCode: kVK_F13, modifiers: 0,
                     label: "F13  (Drucktaste)", spoken: "F13"),
        HotKeyOption(id: "none", keyCode: -1, modifiers: 0,
                     label: "Keine", spoken: ""),
    ]

    static func find(_ id: String) -> HotKeyOption {
        all.first { $0.id == id } ?? all[0]
    }
}

final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    private let d = UserDefaults.standard

    @Published var snipMode: SnipMode { didSet { d.set(snipMode.rawValue, forKey: "snipMode") } }
    @Published var delay: SnipDelay { didSet { d.set(delay.rawValue, forKey: "delay") } }
    @Published var hotKeyID: String { didSet { d.set(hotKeyID, forKey: "hotKeyID"); registerHotKey() } }
    @Published var autoCopyChanges: Bool { didSet { d.set(autoCopyChanges, forKey: "autoCopyChanges") } }
    @Published var autoSave: Bool { didSet { d.set(autoSave, forKey: "autoSave") } }
    @Published var saveFolderPath: String { didSet { d.set(saveFolderPath, forKey: "saveFolderPath") } }
    @Published var promptSave: Bool { didSet { d.set(promptSave, forKey: "promptSave") } }
    @Published var multipleWindows: Bool { didSet { d.set(multipleWindows, forKey: "multipleWindows") } }
    @Published var addBorder: Bool { didSet { d.set(addBorder, forKey: "addBorder") } }
    @Published var borderColor: Int { didSet { d.set(borderColor, forKey: "borderColor") } }
    @Published var borderWidth: Double { didSet { d.set(borderWidth, forKey: "borderWidth") } }
    @Published var theme: AppTheme { didSet { d.set(theme.rawValue, forKey: "theme"); applyTheme() } }

    @Published var penColor: Int { didSet { d.set(penColor, forKey: "penColor") } }
    @Published var penSize: Double { didSet { d.set(penSize, forKey: "penSize") } }
    @Published var highlighterColor: Int { didSet { d.set(highlighterColor, forKey: "hlColor") } }
    @Published var highlighterSize: Double { didSet { d.set(highlighterSize, forKey: "hlSize") } }
    @Published var shapeKind: ShapeKind { didSet { d.set(shapeKind.rawValue, forKey: "shapeKind") } }
    @Published var shapeStroke: Int { didSet { d.set(shapeStroke, forKey: "shapeStroke") } }
    @Published var shapeFill: Int { didSet { d.set(shapeFill, forKey: "shapeFill") } }
    @Published var shapeWidth: Double { didSet { d.set(shapeWidth, forKey: "shapeWidth") } }
    @Published var textColor: Int { didSet { d.set(textColor, forKey: "textColor") } }
    @Published var textSize: Double { didSet { d.set(textSize, forKey: "textSize") } }

    /// Set when the chosen shortcut could not be registered.
    @Published var hotKeyProblem: String?

    private init() {
        d.register(defaults: [
            "snipMode": SnipMode.rectangle.rawValue,
            "delay": 0,
            "hotKeyID": "ctrl-shift-s",
            "autoCopyChanges": true,
            "autoSave": true,
            "saveFolderPath": AppSettings.defaultFolder.path,
            "promptSave": true,
            "multipleWindows": false,
            "addBorder": false,
            "borderColor": 7,
            "borderWidth": 1.0,
            "theme": AppTheme.system.rawValue,
            "penColor": 0,
            "penSize": 4.0,
            "hlColor": 0,
            "hlSize": 16.0,
            "shapeKind": ShapeKind.rectangle.rawValue,
            "shapeStroke": 7,
            "shapeFill": -1,
            "shapeWidth": 4.0,
            "textColor": 0,
            "textSize": 24.0,
        ])
        snipMode = SnipMode(rawValue: d.string(forKey: "snipMode") ?? "") ?? .rectangle
        delay = SnipDelay(rawValue: d.integer(forKey: "delay")) ?? .none
        hotKeyID = d.string(forKey: "hotKeyID") ?? "ctrl-shift-s"
        autoCopyChanges = d.bool(forKey: "autoCopyChanges")
        autoSave = d.bool(forKey: "autoSave")
        saveFolderPath = d.string(forKey: "saveFolderPath") ?? AppSettings.defaultFolder.path
        promptSave = d.bool(forKey: "promptSave")
        multipleWindows = d.bool(forKey: "multipleWindows")
        addBorder = d.bool(forKey: "addBorder")
        borderColor = d.integer(forKey: "borderColor")
        borderWidth = d.double(forKey: "borderWidth")
        theme = AppTheme(rawValue: d.string(forKey: "theme") ?? "") ?? .system
        penColor = d.integer(forKey: "penColor")
        penSize = d.double(forKey: "penSize")
        highlighterColor = d.integer(forKey: "hlColor")
        highlighterSize = d.double(forKey: "hlSize")
        shapeKind = ShapeKind(rawValue: d.string(forKey: "shapeKind") ?? "") ?? .rectangle
        shapeStroke = d.integer(forKey: "shapeStroke")
        shapeFill = d.integer(forKey: "shapeFill")
        shapeWidth = d.double(forKey: "shapeWidth")
        textColor = d.integer(forKey: "textColor")
        textSize = d.double(forKey: "textSize")
    }

    static var defaultFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Pictures", isDirectory: true)
            .appendingPathComponent("Screenshots", isDirectory: true)
    }

    var saveFolderURL: URL { URL(fileURLWithPath: saveFolderPath, isDirectory: true) }

    var hotKey: HotKeyOption { HotKeyOption.find(hotKeyID) }

    func registerHotKey() {
        let option = hotKey
        let ok = HotKeyManager.shared.register(keyCode: option.keyCode, modifiers: option.modifiers)
        hotKeyProblem = ok ? nil : "Diese Tastenkombination wird bereits verwendet. Wählen Sie eine andere aus."
    }

    func applyTheme() {
        switch theme {
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        case .system: NSApp.appearance = nil
        }
    }

    // MARK: Launch at login

    var launchAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    /// Returns an error text when the change failed.
    func setLaunchAtLogin(_ on: Bool) -> String? {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            return nil
        } catch {
            return "Das hat nicht geklappt: \(error.localizedDescription)"
        }
    }
}
