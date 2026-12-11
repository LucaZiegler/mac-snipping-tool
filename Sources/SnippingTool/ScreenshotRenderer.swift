import AppKit
import SwiftUI

/// `SnippingTool --render-screenshots <dir>` renders the README images from the real views
/// (no screen-recording permission needed), then quits.
@MainActor
enum ScreenshotRenderer {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--render-screenshots"), i + 1 < args.count else { return false }
        let dir = URL(fileURLWithPath: args[i + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        render(to: dir)
        return true
    }

    private static func render(to dir: URL) {
        let sample = sampleShot()

        for (name, dark) in [("editor-light", false), ("editor-dark", true)] {
            let c = MainWindowController()
            c.window?.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            c.model.load(SnipResult(image: sample, scale: 2))  // 2200 × 1240 px
            // sample is 1100 × 620 pt; coordinates below are in that space (top-left origin)
            c.model.add(Annotation(kind: .stroke(points: ellipsePoints(center: CGPoint(x: 556, y: 380), rx: 84, ry: 200),
                                                 color: InkPalette.pen(7), width: 5, highlighter: false)))
            c.model.add(Annotation(kind: .stroke(points: [CGPoint(x: 676, y: 218), CGPoint(x: 1068, y: 218)],
                                                 color: InkPalette.highlighter(0), width: 30, highlighter: true)))
            c.model.add(Annotation(kind: .shape(kind: .arrow, from: CGPoint(x: 760, y: 470), to: CGPoint(x: 650, y: 420),
                                                stroke: InkPalette.pen(7), fill: nil, width: 5)))
            c.model.add(Annotation(kind: .text(string: "Rekordquartal!", origin: CGPoint(x: 770, y: 452),
                                               color: InkPalette.pen(7), size: 34)))
            save(window: c.window!, size: CGSize(width: 1240, height: 760), to: dir.appendingPathComponent("\(name).png"))
            c.window?.close()
        }

        let landing = MainWindowController()
        landing.window?.appearance = NSAppearance(named: .aqua)
        save(window: landing.window!, size: CGSize(width: 640, height: 220), to: dir.appendingPathComponent("landing.png"))

        let settings = MainWindowController()
        settings.window?.appearance = NSAppearance(named: .aqua)
        settings.model.showSettings = true
        save(window: settings.window!, size: CGSize(width: 900, height: 760), to: dir.appendingPathComponent("settings.png"))

        let toast = ToastView(title: "Screenshot kopiert", subtitle: "Automatisch im Ordner für Screenshots gespeichert.",
                              hint: "Markup und Freigabe", image: NSImage(cgImage: sample, size: NSSize(width: 1100, height: 620)),
                              onOpen: {}, onClose: {}, onHover: { _ in })
        save(view: toast, appearance: .aqua, to: dir.appendingPathComponent("toast.png"))

        let toolbar = OverlayToolbar(state: OverlayState(mode: .rectangle, purpose: .screenshot))
        save(view: toolbar, appearance: .aqua, to: dir.appendingPathComponent("overlay-toolbar.png"))

        let model = EditorModel()
        let pen = FlyoutPanel { FlyoutContent(id: .pen, model: model) }.fixedSize().padding(20)
        save(view: pen, appearance: .aqua, to: dir.appendingPathComponent("pen-flyout.png"))
    }

    // MARK: Rendering

    private static func settle(_ seconds: Double = 0.6) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private static func save(window: NSWindow, size: CGSize, to url: URL) {
        window.setContentSize(size)
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.orderFront(nil)
        settle()
        (window as? MainWindow)?.model?.fitToWindow()
        settle(0.3)
        guard let view = window.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let img = rep.cgImage else { return }
        write(framed(img, radius: 10 * 2), to: url)
    }

    private static func save<V: View>(view: V, appearance: NSAppearance.Name, to url: URL) {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, appearance == .darkAqua ? .dark : .light))
        renderer.scale = 2
        if let img = renderer.cgImage { write(img, to: url) }
    }

    /// Rounded window corners, hairline border and a soft drop shadow.
    private static func framed(_ img: CGImage, radius: CGFloat) -> CGImage {
        let pad: CGFloat = 80
        let w = CGFloat(img.width) + pad * 2, h = CGFloat(img.height) + pad * 2
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: Int(w), height: Int(h), bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return img }
        let rect = CGRect(x: pad, y: pad, width: CGFloat(img.width), height: CGFloat(img.height))
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 60, color: NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.addPath(path)
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.draw(img, in: rect)
        ctx.restoreGState()
        ctx.addPath(path)
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.25).cgColor)
        ctx.setLineWidth(2)
        ctx.strokePath()
        return ctx.makeImage() ?? img
    }

    private static func write(_ img: CGImage, to url: URL) {
        if let data = ImageExport.pngData(img) { try? data.write(to: url) }
        print("rendered \(url.lastPathComponent) \(img.width)x\(img.height)")
    }

    // MARK: Sample content

    private static func ellipsePoints(center c: CGPoint, rx: CGFloat, ry: CGFloat) -> [CGPoint] {
        (0...64).map { i in
            let t = CGFloat(i) / 64 * 2.15 * .pi - 0.3
            let wobble = 1 + 0.04 * sin(t * 3)
            return CGPoint(x: c.x + cos(t) * rx * wobble, y: c.y + sin(t) * ry * wobble)
        }
    }

    /// A made-up dashboard to annotate (drawn at 550 × 310, rendered 4× → 1100 × 620 pt at 2×).
    private static func sampleShot() -> CGImage {
        let W = 2200, H = 1240
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let ns = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ns
        ctx.scaleBy(x: 4, y: 4)
        let h: CGFloat = 310
        func y(_ top: CGFloat, _ height: CGFloat) -> CGFloat { h - top - height }

        NSColor(white: 0.985, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: 550, height: h).fill()
        NSColor(hex: 0x1F2937).setFill()
        NSRect(x: 0, y: y(0, 36), width: 550, height: 36).fill()
        ("Umsatz-Dashboard" as NSString).draw(at: NSPoint(x: 16, y: y(10, 16)), withAttributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.white])

        ("Umsatz je Quartal" as NSString).draw(at: NSPoint(x: 20, y: y(52, 16)), withAttributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor(hex: 0x111827)])
        let bars: [CGFloat] = [70, 95, 82, 160]
        for (i, v) in bars.enumerated() {
            let x = 40 + CGFloat(i) * 72
            (i == 3 ? NSColor(hex: 0x2563EB) : NSColor(hex: 0x93C5FD)).setFill()
            NSBezierPath(roundedRect: NSRect(x: x, y: y(270 - v, v), width: 44, height: v), xRadius: 4, yRadius: 4).fill()
            ("Q\(i + 1)" as NSString).draw(at: NSPoint(x: x + 14, y: y(276, 12)), withAttributes: [
                .font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor(hex: 0x6B7280)])
        }
        NSColor(hex: 0xE5E7EB).setFill()
        NSRect(x: 30, y: y(270, 1), width: 290, height: 1).fill()

        ("Zusammenfassung" as NSString).draw(at: NSPoint(x: 340, y: y(52, 16)), withAttributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor(hex: 0x111827)])
        let lines = ["Q4 übertrifft alle Erwartungen.", "Neukunden +38 % gegenüber Vorjahr",
                     "Marge stabil bei 24 %", "Kontakt: team@example.com", "Hotline: +49 30 1234567"]
        for (i, l) in lines.enumerated() {
            (l as NSString).draw(at: NSPoint(x: 340, y: y(80 + CGFloat(i) * 22, 14)), withAttributes: [
                .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor(hex: 0x374151)])
        }
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()!
    }
}
