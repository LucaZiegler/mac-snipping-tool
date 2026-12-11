import SwiftUI
import AppKit

/// "Einstellungen" page, shown inside the main window like in Windows.
struct SettingsView: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var settings = AppSettings.shared
    @State private var launchAtLogin = AppSettings.shared.launchAtLogin
    @State private var loginError: String?
    @State private var saveExpanded = false
    @State private var borderExpanded = false
    @State private var themeExpanded = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text("Einstellungen")
                    .font(.system(size: 28, weight: .semibold))
                    .padding(.bottom, 24)

                SectionHeader(title: "Ausschneiden")
                SettingsCard(icon: "doc.on.clipboard", title: "Änderungen automatisch kopieren",
                             subtitle: "Änderungen an Ihrem Screenshot werden automatisch in Ihre Zwischenablage kopiert") {
                    FluentToggle(isOn: $settings.autoCopyChanges)
                }
                ExpanderCard(icon: "square.and.arrow.down", title: "Original-Screenshots automatisch speichern",
                             subtitle: "Originalscreenshots werden im Ordner „Bilder > Screenshots“ gespeichert",
                             expanded: $saveExpanded) {
                    FluentToggle(isOn: $settings.autoSave)
                } content: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Screenshots werden gespeichert in").font(.system(size: 13))
                            Text(settings.saveFolderPath.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                                .font(.system(size: 12)).foregroundStyle(p.textSecondary)
                                .lineLimit(1).truncationMode(.middle)
                        }
                        Spacer()
                        Button("Ändern") { chooseFolder() }.buttonStyle(StandardButtonStyle())
                        Button { model.openScreenshotsFolder() } label: { Image(systemName: "arrow.up.forward.square") }
                            .buttonStyle(SubtleButtonStyle(width: 32, height: 32))
                            .help("Ordner „Screenshots“ öffnen")
                    }
                }
                SettingsCard(icon: "exclamationmark.bubble", title: "Zum Speichern bearbeiteter Screenshots auffordern",
                             subtitle: nil) {
                    FluentToggle(isOn: $settings.promptSave)
                }
                SettingsCard(icon: "macwindow.on.rectangle", title: "Mehrere Fenster",
                             subtitle: "Neue Screenshots in verschiedenen Fenstern öffnen") {
                    FluentToggle(isOn: $settings.multipleWindows)
                }
                ExpanderCard(icon: "square.dashed", title: "Ausschnittkontur",
                             subtitle: "Jedem Screenshot einen Rahmen hinzufügen", expanded: $borderExpanded) {
                    FluentToggle(isOn: $settings.addBorder)
                } content: {
                    HStack(alignment: .top, spacing: 24) {
                        OutlinePreview(color: Color(nsColor: InkPalette.pen(settings.borderColor)),
                                       width: settings.borderWidth, on: settings.addBorder)
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Farbe").font(.system(size: 13))
                            ColorSwatchGrid(colors: InkPalette.pen, names: InkPalette.penNames,
                                            selected: settings.borderColor, columns: 10) { idx in
                                if let idx { settings.borderColor = idx }
                            }
                            HStack {
                                Text("Stärke der Ausschnittkontur").font(.system(size: 13))
                                Spacer()
                                Text("\(Int(settings.borderWidth)) px").font(.system(size: 12)).foregroundStyle(p.textSecondary)
                            }
                            FluentSlider(value: $settings.borderWidth, range: 1...10).frame(width: 300)
                        }
                    }
                }

                SectionHeader(title: "Verknüpfungen")
                SettingsCard(icon: "keyboard", title: "Tastenkombination verwenden",
                             subtitle: "Startet einen neuen Screenshot – auch wenn kein Fenster geöffnet ist.") {
                    ComboBoxButton(text: settings.hotKey.label) { model.toggleFlyout(.hotkey) }
                        .flyoutAnchor(.hotkey)
                }
                if let problem = settings.hotKeyProblem {
                    Text(problem).font(.system(size: 12)).foregroundStyle(Color(hex: 0xC42B1C)).padding(.leading, 16)
                }
                SettingsCard(icon: "power", title: "Bei Anmeldung starten",
                             subtitle: "Snipping Tool läuft im Hintergrund, damit die Tastenkombination immer bereitsteht.") {
                    FluentToggle(isOn: Binding(get: { launchAtLogin }, set: { on in
                        loginError = settings.setLaunchAtLogin(on)
                        launchAtLogin = settings.launchAtLogin
                    }))
                }
                if let loginError {
                    Text(loginError).font(.system(size: 12)).foregroundStyle(Color(hex: 0xC42B1C)).padding(.leading, 16)
                }

                SectionHeader(title: "Darstellung")
                ExpanderCard(icon: "paintpalette", title: "App-Design",
                             subtitle: "Wählen Sie aus, welches App-Design angezeigt werden soll",
                             expanded: $themeExpanded) {
                    Text(settings.theme.title).font(.system(size: 13)).foregroundStyle(p.textSecondary)
                } content: {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(AppTheme.allCases) { t in
                            RadioRow(title: t.title, selected: settings.theme == t) { settings.theme = t }
                        }
                    }
                    .padding(.leading, 40)
                }

                SectionHeader(title: "Info zu dieser App")
                SettingsCard(appIcon: true, title: "Snipping Tool für macOS",
                             subtitle: "Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")") {
                    EmptyView()
                }
            }
            .foregroundStyle(p.text)
            .padding(.horizontal, 56)
            .padding(.top, 28)
            .padding(.bottom, 40)
            .frame(maxWidth: 1000, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private func chooseFolder() {
        guard let window = model.window else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = settings.saveFolderURL
        panel.prompt = "Ordner auswählen"
        panel.beginSheetModal(for: window) { response in
            if response == .OK, let url = panel.url { settings.saveFolderPath = url.path }
        }
    }
}

private struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title).font(.system(size: 14, weight: .semibold)).padding(.top, 20).padding(.bottom, 6)
    }
}

private struct CardHeader<Trailing: View>: View {
    var icon: String?
    var appIcon = false
    let title: String
    let subtitle: String?
    @ViewBuilder var trailing: Trailing
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        HStack(spacing: 16) {
            if appIcon {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 24, height: 24)
            } else if let icon {
                Image(systemName: icon).font(.system(size: 16)).frame(width: 24)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                if let subtitle {
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(p.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 16)
            trailing
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 68)
    }
}

private struct SettingsCard<Trailing: View>: View {
    var icon: String? = nil
    var appIcon = false
    let title: String
    let subtitle: String?
    @ViewBuilder var trailing: Trailing
    @Environment(\.colorScheme) private var scheme

    init(icon: String? = nil, appIcon: Bool = false, title: String, subtitle: String?, @ViewBuilder trailing: () -> Trailing) {
        self.icon = icon
        self.appIcon = appIcon
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        let p = Palette(scheme)
        CardHeader(icon: icon, appIcon: appIcon, title: title, subtitle: subtitle) { trailing }
            .background(RoundedRectangle(cornerRadius: 6).fill(p.card))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(p.cardStroke))
    }
}

private struct ExpanderCard<Trailing: View, Content: View>: View {
    let icon: String
    let title: String
    let subtitle: String?
    @Binding var expanded: Bool
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content
    @State private var hover = false
    @Environment(\.colorScheme) private var scheme

    init(icon: String, title: String, subtitle: String?, expanded: Binding<Bool>,
         @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self._expanded = expanded
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        let p = Palette(scheme)
        VStack(spacing: 0) {
            CardHeader(icon: icon, title: title, subtitle: subtitle) {
                HStack(spacing: 12) {
                    trailing
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .medium))
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .frame(width: 32, height: 32)
                        .background(RoundedRectangle(cornerRadius: 4).fill(hover ? p.subtleHover : .clear))
                        .contentShape(Rectangle())
                        .onHover { hover = $0 }
                        .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { expanded.toggle() } }
                }
            }
            if expanded {
                Rectangle().fill(p.cardStroke).frame(height: 1)
                content
                    .padding(.horizontal, 56)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(p.cardSecondary)
            }
        }
        .background(RoundedRectangle(cornerRadius: 6).fill(p.card))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(p.cardStroke))
    }
}

private struct ComboBoxButton: View {
    let text: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(text).lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .medium))
            }
            .frame(width: 250)
        }
        .buttonStyle(StandardButtonStyle())
    }
}

private struct OutlinePreview: View {
    let color: Color
    let width: Double
    let on: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        ZStack {
            RoundedRectangle(cornerRadius: 2).fill(p.dark ? Color(hex: 0x3A3A3A) : Color.white)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(0..<5, id: \.self) { i in
                    Capsule().fill(p.textSecondary.opacity(0.35)).frame(width: CGFloat([90, 70, 100, 60, 80][i]), height: 5)
                }
            }
            if on {
                Rectangle().strokeBorder(color, lineWidth: CGFloat(width))
            }
        }
        .frame(width: 140, height: 90)
    }
}
