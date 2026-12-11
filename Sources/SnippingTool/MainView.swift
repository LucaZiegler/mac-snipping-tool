import SwiftUI
import AppKit

/// Width at which the ink tools move into the title row (WinUI "Expanded" state).
private let expandedMinWidth: CGFloat = 1060

struct MainView: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var settings = AppSettings.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        GeometryReader { geo in
            let expanded = geo.size.width >= expandedMinWidth
            VStack(spacing: 0) {
                CommandRow(model: model, expanded: expanded)
                if model.showSettings {
                    SettingsView(model: model)
                } else if model.hasImage {
                    if !expanded && !model.isCropping {
                        HStack(spacing: 0) {
                            Spacer(minLength: 0)
                            MiddleTools(model: model)
                            Spacer(minLength: 0)
                        }
                        .frame(height: 44)
                    }
                    ZStack(alignment: .bottom) {
                        CanvasRepresentable(model: model)
                            .background(p.canvasBG)
                        if model.scan != nil {
                            TextActionsBar(model: model).padding(.bottom, 20)
                        }
                    }
                } else {
                    LandingView()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(p.windowBG)
        .overlayPreferenceValue(FlyoutAnchorKey.self) { anchors in
            FlyoutLayer(model: model, anchors: anchors)
        }
        .overlay(alignment: .bottom) {
            if let text = model.banner {
                BannerView(text: text).padding(.bottom, 28).transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .overlay {
            if model.dialog != nil { SaveDialog(model: model) }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Command row (custom title bar)

struct CommandRow: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var settings = AppSettings.shared
    let expanded: Bool

    var body: some View {
        ZStack {
            HStack(spacing: 4) {
                if model.showSettings {
                    Button { model.showSettings = false } label: {
                        Image(systemName: "arrow.left").font(.system(size: 14))
                    }
                    .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
                    .help("Zurück")
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 16, height: 16).padding(.leading, 4)
                    Text("Snipping Tool").font(.system(size: 12))
                } else if model.isCropping {
                    Spacer().frame(width: 4)
                } else {
                    LeftTools(model: model)
                }
                Spacer(minLength: 8)
                if !model.showSettings {
                    RightTools(model: model)
                }
                CaptionButtons(model: model)
            }
            .padding(.leading, 8)
            if expanded && model.hasImage && !model.isCropping && !model.showSettings {
                MiddleTools(model: model)
            }
        }
        .frame(height: 48)
        .background(WindowDragArea())
    }
}

struct LeftTools: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        HStack(spacing: 4) {
            Button { model.requestNewSnip() } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus").font(.system(size: 13, weight: .medium))
                    Text("Neu")
                }
            }
            .buttonStyle(AccentButtonStyle())
            .help("Neuer Screenshot (⌘ N)")
            .padding(.trailing, 4)

            CaptureKindToggle()

            Button { model.toggleFlyout(.snipMode) } label: {
                HStack(spacing: 6) {
                    Image(systemName: settings.snipMode.symbol).font(.system(size: 15))
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                }
            }
            .buttonStyle(SubtleButtonStyle(selected: model.flyout == .snipMode, height: 36))
            .flyoutAnchor(.snipMode)
            .help("Ausschnittbereich")

            Button { model.toggleFlyout(.delay) } label: {
                HStack(spacing: 6) {
                    ZStack(alignment: .bottomTrailing) {
                        Image(systemName: "timer").font(.system(size: 15))
                        if settings.delay != .none {
                            Text("\(settings.delay.rawValue)")
                                .font(.system(size: 8, weight: .bold))
                                .padding(.horizontal, 2)
                                .background(Capsule().fill(Color(nsColor: .windowBackgroundColor)))
                                .offset(x: 5, y: 4)
                        }
                    }
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                }
            }
            .buttonStyle(SubtleButtonStyle(selected: model.flyout == .delay, height: 36))
            .flyoutAnchor(.delay)
            .help("Ausschnitt nach Verzögerung")

            ToolSeparator()

            Button { TextExtractor.run() } label: {
                Image(systemName: "text.viewfinder").font(.system(size: 15))
            }
            .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
            .help("Textextraktor")
        }
    }
}

struct MiddleTools: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        HStack(spacing: 2) {
            inkButton(.pen, symbol: "pencil.tip", help: "Kugelschreiber", flyout: .pen,
                      color: Color(nsColor: InkPalette.pen(settings.penColor)))
            inkButton(.highlighter, symbol: "highlighter", help: "Textmarker", flyout: .highlighter,
                      color: Color(nsColor: InkPalette.highlighter(settings.highlighterColor)))
            inkButton(.eraser, symbol: "eraser", help: "Radierer", flyout: .eraser, color: nil)
            inkButton(.shape, symbol: settings.shapeKind.symbol, help: "Formen", flyout: .shapes, color: nil)
            inkButton(.text, symbol: "textformat", help: "Text hinzufügen", flyout: .text, color: nil)

            ToolSeparator()

            Button { model.beginCrop() } label: { Image(systemName: "crop").font(.system(size: 15)) }
                .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
                .help("Bild zuschneiden")
            Button { model.toggleTextScan() } label: { Image(systemName: "text.magnifyingglass").font(.system(size: 15)) }
                .buttonStyle(SubtleButtonStyle(selected: model.scan != nil, indicator: true, width: 40, height: 36))
                .help("Textaktionen")

            ToolSeparator()

            Button { model.undo() } label: { Image(systemName: "arrow.uturn.backward").font(.system(size: 15)) }
                .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
                .disabled(!model.canUndo)
                .help("Rückgängig machen (⌘ Z)")
            Button { model.redo() } label: { Image(systemName: "arrow.uturn.forward").font(.system(size: 15)) }
                .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
                .disabled(!model.canRedo)
                .help("Wiederherstellen (⌘ Y)")
        }
    }

    private func inkButton(_ tool: Tool, symbol: String, help: String, flyout: FlyoutID, color: Color?) -> some View {
        let selected = model.tool == tool && model.scan == nil
        return Button {
            if model.scan != nil { model.scan = nil }
            if model.tool == tool { model.toggleFlyout(flyout) } else { model.tool = tool; model.flyout = nil }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: symbol).font(.system(size: 15))
                if let color {
                    Capsule().fill(color).frame(width: 14, height: 3)
                        .overlay(Capsule().strokeBorder(Color.gray.opacity(0.5), lineWidth: 0.5))
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if selected {
                    Image(systemName: "chevron.down").font(.system(size: 6, weight: .bold)).offset(x: 9, y: 1)
                }
            }
        }
        .buttonStyle(SubtleButtonStyle(selected: selected, indicator: color == nil, width: 40, height: 36))
        .flyoutAnchor(flyout)
        .help(help)
    }
}

struct RightTools: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        HStack(spacing: 2) {
            if model.isCropping {
                Button { model.toggleFlyout(.zoomMenu) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.magnifyingglass").font(.system(size: 15))
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                    }
                }
                .buttonStyle(SubtleButtonStyle(height: 36))
                .flyoutAnchor(.zoomMenu)
                .help("Zoom")
                Button { model.applyCrop() } label: { Image(systemName: "checkmark").font(.system(size: 15)) }
                    .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
                    .help("Anwenden (Eingabe)")
                Button { model.cancelCrop() } label: { Image(systemName: "xmark").font(.system(size: 14)) }
                    .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
                    .help("Abbrechen (ESC)")
            } else {
                if model.hasImage {
                    Button { model.saveAs() } label: { Image(systemName: "square.and.arrow.down").font(.system(size: 15)) }
                        .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
                        .help("Speichern unter (⌘ S)")
                    Button { model.copyImage() } label: { Image(systemName: "doc.on.doc").font(.system(size: 15)) }
                        .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
                        .help("Kopieren (⌘ C)")
                    Button { model.share() } label: { Image(systemName: "square.and.arrow.up").font(.system(size: 15)) }
                        .buttonStyle(SubtleButtonStyle(width: 40, height: 36))
                        .background(ViewRef { model.shareAnchor = $0 })
                        .help("Teilen")
                    ToolSeparator()
                }
                Button { model.toggleFlyout(.more) } label: { Image(systemName: "ellipsis").font(.system(size: 15)) }
                    .buttonStyle(SubtleButtonStyle(selected: model.flyout == .more, width: 40, height: 36))
                    .flyoutAnchor(.more)
                    .help("Weitere Optionen")
            }
        }
        .padding(.trailing, 4)
    }
}

struct CaptionButtons: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        HStack(spacing: 0) {
            CaptionButton(kind: .minimize) { model.window?.miniaturize(nil) }
            CaptionButton(kind: model.isZoomed ? .restore : .maximize) { model.window?.zoom(nil) }
            CaptionButton(kind: .close) { model.window?.performClose(nil) }
        }
    }
}

// MARK: - Landing page

struct LandingView: View {
    @ObservedObject var settings = AppSettings.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        VStack {
            Spacer()
            Group {
                if settings.hotKey.keyCode >= 0 {
                    Text("Drücken Sie ")
                        + Text(settings.hotKey.spoken).fontWeight(.semibold)
                        + Text(", um einen Bildschirmausschnitt zu erstellen.")
                } else {
                    Text("Wählen Sie „Neu“, um einen Bildschirmausschnitt zu erstellen.")
                }
            }
            .font(.system(size: 14))
            .foregroundStyle(p.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Text actions

struct TextActionsBar: View {
    @ObservedObject var model: EditorModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        HStack(spacing: 4) {
            if let scan = model.scan {
                switch scan.status {
                case .scanning:
                    ProgressView().controlSize(.small).padding(.horizontal, 8)
                    Text("Der ausgewählte Bereich wird auf Text gescannt.").font(.system(size: 13)).padding(.trailing, 8)
                case .empty:
                    Image(systemName: "text.magnifyingglass").padding(.horizontal, 8)
                    Text("Es wurde kein Text erkannt.").font(.system(size: 13)).padding(.trailing, 8)
                case .done:
                    if !scan.selected.isEmpty {
                        Button { model.copyText(scan.selectedText) } label: {
                            Label("Ausgewählten Text kopieren", systemImage: "doc.on.doc").font(.system(size: 13))
                        }
                        .buttonStyle(SubtleButtonStyle(height: 32))
                    } else {
                        Button { model.copyAllText() } label: {
                            Label("Gesamten Text kopieren", systemImage: "doc.on.doc").font(.system(size: 13))
                        }
                        .buttonStyle(SubtleButtonStyle(height: 32))
                    }
                    ToolSeparator()
                    HStack(spacing: 0) {
                        Button { model.quickRedact() } label: {
                            Label("Schnelle Maskierung", systemImage: "eye.slash").font(.system(size: 13))
                        }
                        .buttonStyle(SubtleButtonStyle(height: 32))
                        Button { model.toggleFlyout(.redact) } label: {
                            Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                        }
                        .buttonStyle(SubtleButtonStyle(width: 24, height: 32))
                        .flyoutAnchor(.redact)
                        .help("Optionen für schnelle Bearbeitung")
                    }
                    if model.hasRedactions {
                        Button { model.removeAllRedactions() } label: {
                            Image(systemName: "arrow.counterclockwise").font(.system(size: 14))
                        }
                        .buttonStyle(SubtleButtonStyle(width: 36, height: 32))
                        .help("Alle Bearbeitungen entfernen")
                    }
                }
            }
            ToolSeparator()
            Button { model.scan = nil } label: { Image(systemName: "xmark").font(.system(size: 12)) }
                .buttonStyle(SubtleButtonStyle(width: 36, height: 32))
                .help("Schließen (ESC)")
        }
        .foregroundStyle(p.text)
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 8).fill(p.flyout))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(p.flyoutStroke))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
    }
}

// MARK: - Flyouts

/// Tracks where the open flyout's button is and hands that to the popup window.
struct FlyoutLayer: View {
    @ObservedObject var model: EditorModel
    let anchors: [FlyoutID: Anchor<CGRect>]

    private struct Placement: Equatable {
        var id: FlyoutID?
        var rect: CGRect?
    }

    var body: some View {
        GeometryReader { proxy in
            let anchor = model.flyout.flatMap { anchors[$0] ?? (($0 == .zoomMenu) ? anchors[.more] : nil) }
            let placement = Placement(id: model.flyout, rect: anchor.map { proxy[$0] })
            Color.clear
                .allowsHitTesting(false)
                .onAppear { model.flyoutPresenter.sync(id: placement.id, anchor: placement.rect) }
                .onChange(of: placement) { _, new in
                    model.flyoutPresenter.sync(id: new.id, anchor: new.rect)
                }
        }
        .allowsHitTesting(false)
    }
}

struct FlyoutContent: View {
    let id: FlyoutID
    @ObservedObject var model: EditorModel
    @ObservedObject var settings = AppSettings.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        Group {
            switch id {
            case .snipMode:
                VStack(spacing: 2) {
                    ForEach(SnipMode.allCases) { mode in
                        MenuRow(symbol: mode.symbol, title: mode.title, selected: settings.snipMode == mode) {
                            settings.snipMode = mode
                            model.flyout = nil
                        }
                    }
                }
            case .delay:
                VStack(spacing: 2) {
                    ForEach(SnipDelay.allCases) { d in
                        MenuRow(symbol: d == .none ? "timer" : "\(d.rawValue).circle", title: d.title, selected: settings.delay == d) {
                            settings.delay = d
                            model.flyout = nil
                        }
                    }
                }
            case .more:
                VStack(spacing: 2) {
                    if model.hasImage {
                        MenuRow(symbol: "plus.magnifyingglass", title: "Zoom") { model.flyout = .zoomMenu }
                        MenuRow(symbol: "ruler", title: model.rulerVisible ? "Lineal ausblenden" : "Lineal einblenden") {
                            model.toggleRuler()
                        }
                        MenuDivider()
                    }
                    MenuRow(symbol: "folder", title: "Datei öffnen", shortcut: "⌘O") { model.openFile() }
                    MenuRow(symbol: "photo.on.rectangle", title: "Ordner „Screenshots“ öffnen") { model.openScreenshotsFolder() }
                    MenuRow(symbol: "printer", title: "Drucken", shortcut: "⌘P", enabled: model.hasImage) {
                        model.flyout = nil
                        model.printImage()
                    }
                    MenuDivider()
                    MenuRow(symbol: "gearshape", title: "Einstellungen", shortcut: "⌘,") {
                        model.flyout = nil
                        model.showSettings = true
                    }
                    MenuRow(symbol: "power", title: "Snipping Tool beenden", shortcut: "⌘Q") { NSApp.terminate(nil) }
                }
            case .zoomMenu:
                VStack(spacing: 2) {
                    HStack {
                        Text("Zoom").font(.system(size: 13)).foregroundStyle(p.textSecondary)
                        Spacer()
                        Text("\(Int((model.zoom * 100).rounded())) %").font(.system(size: 13, weight: .semibold))
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    MenuDivider()
                    MenuRow(symbol: "1.magnifyingglass", title: "Tatsächliche Größe", shortcut: "⌘0") { model.setZoom(1) }
                    MenuRow(symbol: "plus.magnifyingglass", title: "Vergrößern", shortcut: "⌘+") { model.zoomIn() }
                    MenuRow(symbol: "minus.magnifyingglass", title: "Verkleinern", shortcut: "⌘−") { model.zoomOut() }
                    MenuRow(symbol: "arrow.up.left.and.arrow.down.right", title: "An Fenstergröße anpassen", shortcut: "⌘9") {
                        model.fitToWindow()
                    }
                }
            case .pen:
                InkFlyout(colors: InkPalette.pen, names: InkPalette.penNames,
                          selected: $settings.penColor, size: $settings.penSize, range: 1...24)
            case .highlighter:
                InkFlyout(colors: InkPalette.highlighter, names: InkPalette.highlighterNames,
                          selected: $settings.highlighterColor, size: $settings.highlighterSize, range: 4...40)
            case .text:
                InkFlyout(colors: InkPalette.pen, names: InkPalette.penNames,
                          selected: $settings.textColor, size: $settings.textSize, range: 10...96, sizeTitle: "Schriftgrad")
            case .eraser:
                VStack(spacing: 2) {
                    MenuRow(symbol: "trash", title: "Alle Markups löschen") {
                        model.flyout = nil
                        model.clearAllMarkups()
                    }
                }
            case .shapes:
                ShapesFlyout()
            case .redact:
                VStack(spacing: 2) {
                    MenuRow(title: "E-Mail-Adressen", checked: model.redactEmails) { model.redactEmails.toggle() }
                    MenuRow(title: "Telefonnummern", checked: model.redactPhones) { model.redactPhones.toggle() }
                }
            case .hotkey:
                VStack(spacing: 2) {
                    ForEach(HotKeyOption.all) { option in
                        MenuRow(title: option.label, selected: settings.hotKeyID == option.id) {
                            settings.hotKeyID = option.id
                            model.flyout = nil
                        }
                    }
                }
            }
        }
        .foregroundStyle(p.text)
    }
}

struct InkFlyout: View {
    let colors: [UInt32]
    let names: [String]
    @Binding var selected: Int
    @Binding var size: Double
    let range: ClosedRange<Double>
    var sizeTitle = "Größe"
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        VStack(alignment: .leading, spacing: 10) {
            ColorSwatchGrid(colors: colors, names: names, selected: selected, columns: 6) { idx in
                if let idx { selected = idx }
            }
            MenuDivider()
            HStack {
                Text(sizeTitle).font(.system(size: 13))
                Spacer()
                Text("\(Int(size))").font(.system(size: 12)).foregroundStyle(p.textSecondary)
            }
            FluentSlider(value: $size, range: range)
        }
        .padding(12)
        .frame(width: 236)
    }
}

struct ShapesFlyout: View {
    @ObservedObject var settings = AppSettings.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        let compact = InkPalette.compact.map { InkPalette.pen[$0] }
        let compactNames = InkPalette.compact.map { InkPalette.penNames[$0] }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                ForEach(ShapeKind.allCases) { kind in
                    Button { settings.shapeKind = kind } label: {
                        Image(systemName: kind.symbol).font(.system(size: 15))
                    }
                    .buttonStyle(SubtleButtonStyle(selected: settings.shapeKind == kind, indicator: true, width: 44, height: 36))
                    .help(kind.title)
                }
            }
            MenuDivider()
            Text("Umriss").font(.system(size: 12)).foregroundStyle(p.textSecondary)
            ColorSwatchGrid(colors: compact, names: compactNames,
                            selected: InkPalette.compact.firstIndex(of: settings.shapeStroke), columns: 5) { idx in
                if let idx { settings.shapeStroke = InkPalette.compact[idx] }
            }
            if settings.shapeKind == .rectangle || settings.shapeKind == .ellipse {
                Text("Füllen").font(.system(size: 12)).foregroundStyle(p.textSecondary)
                ColorSwatchGrid(colors: compact, names: compactNames,
                                selected: settings.shapeFill < 0 ? nil : InkPalette.compact.firstIndex(of: settings.shapeFill),
                                columns: 6, includeNone: true) { idx in
                    settings.shapeFill = idx.map { InkPalette.compact[$0] } ?? -1
                }
            }
            MenuDivider()
            HStack {
                Text("Strichstärke").font(.system(size: 13))
                Spacer()
                Text("\(Int(settings.shapeWidth))").font(.system(size: 12)).foregroundStyle(p.textSecondary)
            }
            FluentSlider(value: $settings.shapeWidth, range: 1...24)
        }
        .padding(12)
        .frame(width: 216)
    }
}

// MARK: - Dialog & banner

struct SaveDialog: View {
    @ObservedObject var model: EditorModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        ZStack {
            p.smoke.contentShape(Rectangle()).onTapGesture {}
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Möchten Sie Ihre Arbeit speichern?").font(.system(size: 20, weight: .semibold))
                    Text("Es sind nicht gespeicherte Änderungen vorhanden.").font(.system(size: 13))
                }
                .foregroundStyle(p.text)
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(p.dialog)
                HStack(spacing: 8) {
                    Button("Speichern") {
                        model.dialog = nil
                        model.saveAs { ok in if ok { model.window?.close() } }
                    }
                    .buttonStyle(AccentButtonStyle(fullWidth: true))
                    .keyboardShortcut(.defaultAction)
                    Button("Nicht speichern") {
                        model.dialog = nil
                        model.isDirty = false
                        model.window?.close()
                    }
                    .buttonStyle(StandardButtonStyle(fullWidth: true))
                    Button("Abbrechen") { model.dialog = nil }
                        .buttonStyle(StandardButtonStyle(fullWidth: true))
                        .keyboardShortcut(.cancelAction)
                }
                .padding(24)
                .background(p.dialogFooter)
            }
            .frame(width: 440)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(p.flyoutStroke))
            .shadow(color: .black.opacity(0.3), radius: 24, y: 10)
        }
    }
}

struct BannerView: View {
    let text: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(p.accent)
            Text(text).font(.system(size: 13)).foregroundStyle(p.text)
        }
        .padding(.horizontal, 16)
        .frame(height: 40)
        .background(RoundedRectangle(cornerRadius: 8).fill(p.flyout))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(p.flyoutStroke))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .allowsHitTesting(false)
    }
}
