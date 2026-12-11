import SwiftUI
import AppKit

// MARK: - Colors

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

/// Windows 11 (WinUI 3 / Fluent) theme resources, light and dark.
struct Palette {
    let dark: Bool
    init(_ scheme: ColorScheme) { dark = scheme == .dark }

    var windowBG: Color { dark ? Color(hex: 0x202020) : Color(hex: 0xF3F3F3) }
    var canvasBG: Color { dark ? Color(hex: 0x1C1C1C) : Color(hex: 0xE9E9E9) }
    var card: Color { dark ? Color(hex: 0x2B2B2B) : Color(hex: 0xFBFBFB) }
    var cardSecondary: Color { dark ? Color(hex: 0x272727) : Color(hex: 0xF7F7F7) }
    var cardStroke: Color { dark ? Color(hex: 0x1D1D1D) : Color(hex: 0xE5E5E5) }
    var text: Color { dark ? .white : Color(hex: 0x1B1B1B) }
    var textSecondary: Color { dark ? Color(hex: 0xC8C8C8) : Color(hex: 0x5F5F5F) }
    var textDisabled: Color { dark ? Color(hex: 0x5D5D5D) : Color(hex: 0xA0A0A0) }
    var subtleHover: Color { dark ? Color.white.opacity(0.061) : Color.black.opacity(0.037) }
    var subtlePressed: Color { dark ? Color.white.opacity(0.042) : Color.black.opacity(0.024) }
    var subtleSelected: Color { dark ? Color.white.opacity(0.084) : Color.black.opacity(0.058) }
    var accent: Color { dark ? Color(hex: 0x60CDFF) : Color(hex: 0x005FB8) }
    var accentHover: Color { dark ? Color(hex: 0x5BBDEB) : Color(hex: 0x196EBF) }
    var accentPressed: Color { dark ? Color(hex: 0x56A9D3) : Color(hex: 0x327EC7) }
    var onAccent: Color { dark ? .black : .white }
    var control: Color { dark ? Color(hex: 0x2D2D2D) : Color(hex: 0xFEFEFE) }
    var controlHover: Color { dark ? Color(hex: 0x323232) : Color(hex: 0xF9F9F9) }
    var controlPressed: Color { dark ? Color(hex: 0x272727) : Color(hex: 0xF5F5F5) }
    var controlStroke: Color { dark ? Color(hex: 0x353535) : Color(hex: 0xE3E3E3) }
    var flyout: Color { dark ? Color(hex: 0x2C2C2C) : Color(hex: 0xF9F9F9) }
    var flyoutStroke: Color { dark ? Color.black.opacity(0.4) : Color.black.opacity(0.1) }
    var divider: Color { dark ? Color.white.opacity(0.084) : Color.black.opacity(0.08) }
    var closeRed: Color { Color(hex: 0xC42B1C) }
    var dialog: Color { dark ? Color(hex: 0x2B2B2B) : .white }
    var dialogFooter: Color { dark ? Color(hex: 0x202020) : Color(hex: 0xF3F3F3) }
    var smoke: Color { Color.black.opacity(dark ? 0.45 : 0.3) }

    static let accentNS = NSColor(name: nil) { app in
        app.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(hex: 0x60CDFF) : NSColor(hex: 0x005FB8)
    }
}

/// Default pen palette of the Windows Ink toolbar (6 × 5).
enum InkPalette {
    static let pen: [UInt32] = [
        0x000000, 0xFFFFFF, 0xD1D3D4, 0xA7A9AC, 0x808285, 0x58595B,
        0xB31564, 0xE61B1B, 0xFF5500, 0xFFAA00, 0xFFCE00, 0xFFE600,
        0xA2E61B, 0x26E600, 0x008055, 0x00AACC, 0x004DE6, 0x3D00B8,
        0x6600CC, 0x600080, 0xF7D7C4, 0xBB9167, 0x8E562E, 0x613D30,
        0xFF80FF, 0xFFC680, 0xFFFF80, 0x80FF9E, 0x80D6FF, 0xBCB3FF,
    ]
    static let penNames: [String] = [
        "Schwarz", "Weiß", "Silber", "Grau", "Eisengrau", "Dunkelgrau",
        "Himbeere", "Rot", "Rotorange", "Orange", "Gold", "Gelb",
        "Grasgrün", "Grün", "Dunkelgrün", "Blaugrün", "Blau", "Indigoblau",
        "Lila", "Dunkellila", "Beige", "Hellbraun", "Braun", "Dunkelbraun",
        "Pastellrosa", "Pastellorange", "Pastellgelb", "Pastellgrün", "Pastellblau", "Pastelllila",
    ]
    static let highlighter: [UInt32] = [0xFFFF00, 0x00FF00, 0x00FFFF, 0xFF00FF, 0xFF8000, 0x3D9BFF]
    static let highlighterNames = ["Gelb", "Grün", "Türkis", "Pink", "Orange", "Blau"]
    /// Compact row used for shapes, text and the snip outline.
    static let compact: [Int] = [0, 1, 3, 7, 9, 11, 13, 16, 18, 24]

    static func pen(_ i: Int) -> NSColor { NSColor(hex: pen[min(max(i, 0), pen.count - 1)]) }
    static func highlighter(_ i: Int) -> NSColor { NSColor(hex: highlighter[min(max(i, 0), highlighter.count - 1)]) }
}

// MARK: - Buttons

/// WinUI "SubtleButton": transparent until hovered.
struct SubtleButtonStyle: ButtonStyle {
    var selected = false
    var indicator = false
    var width: CGFloat? = nil
    var height: CGFloat = 36
    var hPadding: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        SubtleButtonBody(configuration: configuration, selected: selected, indicator: indicator,
                         width: width, height: height, hPadding: hPadding)
    }
}

private struct SubtleButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let selected: Bool
    let indicator: Bool
    let width: CGFloat?
    let height: CGFloat
    let hPadding: CGFloat
    @State private var hover = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let p = Palette(scheme)
        let bg: Color = {
            if !isEnabled { return .clear }
            if configuration.isPressed { return p.subtlePressed }
            if selected { return p.subtleSelected }
            return hover ? p.subtleHover : .clear
        }()
        configuration.label
            .foregroundStyle(isEnabled ? (configuration.isPressed ? p.textSecondary : p.text) : p.textDisabled)
            .padding(.horizontal, width == nil ? hPadding : 0)
            .frame(width: width, height: height)
            .background(RoundedRectangle(cornerRadius: 4).fill(bg))
            .overlay(alignment: .bottom) {
                if selected && indicator {
                    Capsule().fill(p.accent).frame(width: 16, height: 3).padding(.bottom, 1)
                }
            }
            .contentShape(Rectangle())
            .onHover { hover = $0 }
    }
}

/// WinUI "AccentButtonStyle".
struct AccentButtonStyle: ButtonStyle {
    var height: CGFloat = 32
    var fullWidth = false

    func makeBody(configuration: Configuration) -> some View {
        AccentButtonBody(configuration: configuration, height: height, fullWidth: fullWidth)
    }
}

private struct AccentButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let height: CGFloat
    let fullWidth: Bool
    @State private var hover = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        configuration.label
            .font(.system(size: 13))
            .foregroundStyle(configuration.isPressed ? p.onAccent.opacity(0.8) : p.onAccent)
            .padding(.horizontal, 12)
            .frame(height: height)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(RoundedRectangle(cornerRadius: 4)
                .fill(configuration.isPressed ? p.accentPressed : (hover ? p.accentHover : p.accent)))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.white.opacity(0.08)))
            .contentShape(Rectangle())
            .onHover { hover = $0 }
    }
}

/// WinUI default "Button".
struct StandardButtonStyle: ButtonStyle {
    var height: CGFloat = 32
    var fullWidth = false

    func makeBody(configuration: Configuration) -> some View {
        StandardButtonBody(configuration: configuration, height: height, fullWidth: fullWidth)
    }
}

private struct StandardButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let height: CGFloat
    let fullWidth: Bool
    @State private var hover = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let p = Palette(scheme)
        configuration.label
            .font(.system(size: 13))
            .foregroundStyle(isEnabled ? (configuration.isPressed ? p.textSecondary : p.text) : p.textDisabled)
            .padding(.horizontal, 12)
            .frame(height: height)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(RoundedRectangle(cornerRadius: 4)
                .fill(configuration.isPressed ? p.controlPressed : (hover ? p.controlHover : p.control)))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(p.controlStroke))
            .contentShape(Rectangle())
            .onHover { hover = $0 }
    }
}

// MARK: - Window chrome

struct CaptionButton: View {
    enum Kind { case minimize, maximize, restore, close }
    let kind: Kind
    let action: () -> Void
    @State private var hover = false
    @State private var pressed = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        let isClose = kind == .close
        let bg: Color = hover ? (isClose ? p.closeRed.opacity(pressed ? 0.9 : 1) : (pressed ? p.subtlePressed : p.subtleHover)) : .clear
        glyph
            .stroke(hover && isClose ? Color.white : p.text, lineWidth: 1)
            .frame(width: 10, height: 10)
            .frame(width: 46, height: 48)
            .background(bg)
            .contentShape(Rectangle())
            .onHover { hover = $0 }
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded { v in
                    pressed = false
                    if CGRect(x: 0, y: 0, width: 46, height: 48).contains(v.location) { action() }
                })
            .help(help)
    }

    private var help: String {
        switch kind {
        case .minimize: return "Minimieren"
        case .maximize: return "Maximieren"
        case .restore: return "Wiederherstellen"
        case .close: return "Schließen"
        }
    }

    private var glyph: Path {
        var path = Path()
        switch kind {
        case .minimize:
            path.move(to: CGPoint(x: 0, y: 5.5))
            path.addLine(to: CGPoint(x: 10, y: 5.5))
        case .maximize:
            path.addRoundedRect(in: CGRect(x: 0.5, y: 0.5, width: 9, height: 9), cornerSize: CGSize(width: 1.5, height: 1.5))
        case .restore:
            path.addRoundedRect(in: CGRect(x: 0.5, y: 2.5, width: 7, height: 7), cornerSize: CGSize(width: 1.2, height: 1.2))
            path.move(to: CGPoint(x: 2.5, y: 2.5))
            path.addLine(to: CGPoint(x: 2.5, y: 1.5))
            path.addQuadCurve(to: CGPoint(x: 3.5, y: 0.5), control: CGPoint(x: 2.5, y: 0.5))
            path.addLine(to: CGPoint(x: 8.5, y: 0.5))
            path.addQuadCurve(to: CGPoint(x: 9.5, y: 1.5), control: CGPoint(x: 9.5, y: 0.5))
            path.addLine(to: CGPoint(x: 9.5, y: 6.5))
            path.addQuadCurve(to: CGPoint(x: 8.5, y: 7.5), control: CGPoint(x: 9.5, y: 7.5))
            path.addLine(to: CGPoint(x: 7.5, y: 7.5))
        case .close:
            path.move(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: 10, y: 10))
            path.move(to: CGPoint(x: 10, y: 0))
            path.addLine(to: CGPoint(x: 0, y: 10))
        }
        return path
    }
}

/// Empty title-bar space: drags the window, double-click maximizes.
struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class DragView: NSView {
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                window?.zoom(nil)
            } else {
                window?.performDrag(with: event)
            }
        }
        override var mouseDownCanMoveWindow: Bool { true }
    }
}

/// Hands out the backing NSView, e.g. as an anchor for the share picker.
struct ViewRef: NSViewRepresentable {
    let onResolve: (NSView) -> Void
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async { onResolve(v) }
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Flyouts

enum FlyoutID: Hashable {
    case snipMode, delay, more, zoomMenu, pen, highlighter, eraser, shapes, text, redact, hotkey
}

struct FlyoutAnchorKey: PreferenceKey {
    static var defaultValue: [FlyoutID: Anchor<CGRect>] = [:]
    static func reduce(value: inout [FlyoutID: Anchor<CGRect>], nextValue: () -> [FlyoutID: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

extension View {
    func flyoutAnchor(_ id: FlyoutID) -> some View {
        anchorPreference(key: FlyoutAnchorKey.self, value: .bounds) { [id: $0] }
    }
}

struct FlyoutPanel<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        content
            .padding(4)
            .background(RoundedRectangle(cornerRadius: 8).fill(p.flyout))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(p.flyoutStroke))
            .shadow(color: .black.opacity(p.dark ? 0.35 : 0.14), radius: 16, x: 0, y: 8)
    }
}

struct MenuRow: View {
    var symbol: String? = nil
    var title: String
    var shortcut: String? = nil
    var selected = false
    var checked: Bool? = nil
    var enabled = true
    let action: () -> Void
    @State private var hover = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        Button(action: action) {
            HStack(spacing: 12) {
                if let checked {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .opacity(checked ? 1 : 0)
                        .frame(width: 16)
                }
                if let symbol {
                    Image(systemName: symbol).font(.system(size: 14)).frame(width: 18)
                }
                Text(title).font(.system(size: 13))
                Spacer(minLength: 24)
                if let shortcut {
                    Text(shortcut).font(.system(size: 12)).foregroundStyle(p.textSecondary)
                }
            }
            .foregroundStyle(enabled ? p.text : p.textDisabled)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .frame(minWidth: 200)
            .background(RoundedRectangle(cornerRadius: 4)
                .fill(enabled && (hover || selected) ? p.subtleHover : Color.clear))
            .overlay(alignment: .leading) {
                if selected {
                    Capsule().fill(p.accent).frame(width: 3, height: 16)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hover = $0 }
    }
}

struct MenuDivider: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Rectangle().fill(Palette(scheme).divider).frame(height: 1).padding(.vertical, 2).padding(.horizontal, -4)
    }
}

struct ToolSeparator: View {
    var height: CGFloat = 20
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Rectangle().fill(Palette(scheme).divider).frame(width: 1, height: height).padding(.horizontal, 4)
    }
}

// MARK: - Inputs

struct FluentSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    @State private var dragging = false
    @State private var hover = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        GeometryReader { g in
            let w = g.size.width
            let frac = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
            let x = CGFloat(frac) * (w - 20) + 10
            ZStack(alignment: .leading) {
                Capsule().fill(p.textSecondary.opacity(0.55)).frame(height: 4)
                Capsule().fill(p.accent).frame(width: max(x, 4), height: 4)
                Circle()
                    .fill(p.control)
                    .overlay(Circle().strokeBorder(p.controlStroke))
                    .overlay(Circle().fill(p.accent).frame(width: dragging ? 10 : (hover ? 14 : 12)))
                    .frame(width: 20, height: 20)
                    .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
                    .offset(x: x - 10)
            }
            .frame(height: g.size.height)
            .contentShape(Rectangle())
            .onHover { hover = $0 }
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    dragging = true
                    let f = min(max((v.location.x - 10) / (w - 20), 0), 1)
                    var nv = range.lowerBound + Double(f) * (range.upperBound - range.lowerBound)
                    nv = (nv / step).rounded() * step
                    value = min(max(nv, range.lowerBound), range.upperBound)
                }
                .onEnded { _ in dragging = false })
        }
        .frame(height: 24)
    }
}

/// WinUI ToggleSwitch with the "Ein"/"Aus" label on the left.
struct FluentToggle: View {
    @Binding var isOn: Bool
    var showLabel = true
    @State private var hover = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        HStack(spacing: 12) {
            if showLabel {
                Text(isOn ? "Ein" : "Aus").font(.system(size: 13)).foregroundStyle(p.text).frame(minWidth: 24, alignment: .trailing)
            }
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? (hover ? p.accentHover : p.accent) : (hover ? p.subtleHover : Color.clear))
                    .overlay(Capsule().strokeBorder(isOn ? Color.clear : p.textSecondary, lineWidth: 1))
                    .frame(width: 40, height: 20)
                Circle()
                    .fill(isOn ? p.onAccent : p.textSecondary)
                    .frame(width: hover ? 14 : 12, height: hover ? 14 : 12)
                    .padding(.horizontal, hover ? 3 : 4)
            }
            .animation(.easeOut(duration: 0.12), value: isOn)
        }
        .contentShape(Rectangle())
        .onTapGesture { isOn.toggle() }
        .onHover { hover = $0 }
    }
}

struct RadioRow: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    @State private var hover = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(selected ? p.accent : p.control)
                    .overlay(Circle().strokeBorder(selected ? Color.clear : p.textSecondary, lineWidth: 1))
                    .frame(width: 20, height: 20)
                if selected {
                    Circle().fill(p.onAccent).frame(width: hover ? 12 : 10, height: hover ? 12 : 10)
                }
            }
            Text(title).font(.system(size: 13)).foregroundStyle(p.text)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .onHover { hover = $0 }
    }
}

struct ColorSwatchGrid: View {
    let colors: [UInt32]
    var names: [String] = []
    let selected: Int?
    var columns = 6
    var includeNone = false
    let onSelect: (Int?) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        let total = colors.count + (includeNone ? 1 : 0)
        let rows = Int(ceil(Double(total) / Double(columns)))
        VStack(alignment: .leading, spacing: 4) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: 4) {
                    ForEach(0..<columns, id: \.self) { c in
                        let slot = r * columns + c
                        if slot < total {
                            let idx: Int? = includeNone ? (slot == 0 ? nil : slot - 1) : slot
                            swatch(idx, p: p)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func swatch(_ idx: Int?, p: Palette) -> some View {
        let isSelected = idx == selected
        ZStack {
            if let idx {
                Circle().fill(Color(hex: colors[idx])).frame(width: 22, height: 22)
                    .overlay(Circle().strokeBorder(Color.gray.opacity(0.45), lineWidth: 0.5))
            } else {
                Circle().strokeBorder(p.textSecondary, lineWidth: 1).frame(width: 22, height: 22)
                    .overlay(Rectangle().fill(Color.red).frame(width: 1.5, height: 24).rotationEffect(.degrees(45)))
                    .clipShape(Circle())
            }
            Circle().strokeBorder(isSelected ? p.accent : Color.clear, lineWidth: 2).frame(width: 30, height: 30)
        }
        .frame(width: 32, height: 32)
        .contentShape(Rectangle())
        .onTapGesture { onSelect(idx) }
        .help(idx.flatMap { $0 < names.count ? names[$0] : nil } ?? (idx == nil ? "Keine Füllung" : ""))
    }
}
