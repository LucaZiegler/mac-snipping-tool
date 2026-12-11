import AppKit
import SwiftUI

final class ToastPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Windows-style notification in the lower right corner.
enum Toast {
    private static var panel: ToastPanel?
    private static var timer: Timer?
    private static var hovering = false

    static func show(result: SnipResult, onOpen: @escaping () -> Void) {
        let image = NSImage(cgImage: result.image,
                            size: NSSize(width: CGFloat(result.image.width) / result.scale,
                                         height: CGFloat(result.image.height) / result.scale))
        let subtitle = result.savedURL != nil
            ? "Automatisch im Ordner für Screenshots gespeichert."
            : "Der Screenshot wurde in die Zwischenablage kopiert."
        present(ToastView(title: "Screenshot kopiert", subtitle: subtitle, hint: "Markup und Freigabe", image: image,
                          onOpen: { dismiss(); onOpen() },
                          onClose: { dismiss() },
                          onHover: { hover($0) }))
    }

    static func showText(_ title: String, subtitle: String) {
        present(ToastView(title: title, subtitle: subtitle, hint: nil, image: nil,
                          onOpen: { dismiss() },
                          onClose: { dismiss() },
                          onHover: { hover($0) }))
    }

    private static func present(_ view: ToastView) {
        dismiss(animated: false)
        let host = NSHostingView(rootView: view)
        let size = host.fittingSize
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        let frame = NSRect(x: vf.maxX - size.width - 4, y: vf.minY + 4, width: size.width, height: size.height)
        let p = ToastPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.contentView = host
        p.setFrame(frame.offsetBy(dx: 48, dy: 0), display: false)
        p.alphaValue = 0
        p.orderFrontRegardless()
        panel = p
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.1, 0.9, 0.2, 1)
            p.animator().setFrame(frame, display: true)
            p.animator().alphaValue = 1
        }
        schedule()
    }

    private static func schedule() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 6, repeats: false) { _ in
            if !hovering { dismiss() }
        }
    }

    private static func hover(_ on: Bool) {
        hovering = on
        if !on { schedule() }
    }

    static func dismiss(animated: Bool = true) {
        timer?.invalidate()
        timer = nil
        hovering = false
        guard let p = panel else { return }
        panel = nil
        guard animated else { p.orderOut(nil); return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            p.animator().alphaValue = 0
            p.animator().setFrame(p.frame.offsetBy(dx: 32, dy: 0), display: true)
        }, completionHandler: { p.orderOut(nil) })
    }
}

struct ToastView: View {
    let title: String
    let subtitle: String
    let hint: String?
    let image: NSImage?
    let onOpen: () -> Void
    let onClose: () -> Void
    let onHover: (Bool) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 16, height: 16)
                Text("Snipping Tool").font(.system(size: 12)).foregroundStyle(p.text)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 11))
                }
                .buttonStyle(SubtleButtonStyle(width: 32, height: 28))
                .help("Schließen")
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .padding(.top, 8)

            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(p.text)
                Text(subtitle).font(.system(size: 13)).foregroundStyle(p.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let hint {
                    Text(hint).font(.system(size: 13)).foregroundStyle(p.textSecondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)

            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 332, maxHeight: 186)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(p.cardStroke))
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
            }
            Spacer().frame(height: 16)
        }
        .frame(width: 364)
        .background(RoundedRectangle(cornerRadius: 8).fill(p.dark ? Color(hex: 0x2B2B2B) : Color(hex: 0xEEEEEE)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(p.flyoutStroke))
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onHover(perform: onHover)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .shadow(color: .black.opacity(0.28), radius: 12, x: 0, y: 6)
    }
}
