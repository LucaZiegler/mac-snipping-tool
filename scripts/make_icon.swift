// Renders the app icon (1024 px PNG): blue squircle, dashed snip frame, scissors.
import AppKit

let out = CommandLine.arguments[1]
let size: CGFloat = 1024
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
let rect = NSRect(x: 100, y: 100, width: 824, height: 824)
let shape = NSBezierPath(roundedRect: rect, xRadius: 185, yRadius: 185)
NSGraphicsContext.current?.saveGraphicsState()
let shadow = NSShadow(); shadow.shadowBlurRadius = 24; shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.shadowColor = NSColor.black.withAlphaComponent(0.3); shadow.set()
NSGradient(colors: [NSColor(srgbRed: 0.24, green: 0.66, blue: 1, alpha: 1),
                    NSColor(srgbRed: 0.0, green: 0.33, blue: 0.80, alpha: 1)])!.draw(in: shape, angle: -70)
NSGraphicsContext.current?.restoreGraphicsState()
let frame = NSBezierPath(roundedRect: NSRect(x: 250, y: 330, width: 524, height: 400), xRadius: 36, yRadius: 36)
frame.lineWidth = 34
frame.setLineDash([70, 44], count: 2, phase: 0)
NSColor.white.withAlphaComponent(0.95).setStroke()
frame.stroke()
if let sym = NSImage(systemSymbolName: "scissors", accessibilityDescription: nil)?
    .withSymbolConfiguration(.init(pointSize: 300, weight: .semibold)) {
    let tinted = NSImage(size: sym.size)
    tinted.lockFocus(); sym.draw(at: .zero, from: .zero, operation: .sourceOver, fraction: 1)
    NSColor.white.set(); NSRect(origin: .zero, size: sym.size).fill(using: .sourceAtop); tinted.unlockFocus()
    let w: CGFloat = 400, h = w * sym.size.height / sym.size.width
    tinted.draw(in: NSRect(x: 480, y: 170, width: w, height: h))
}
img.unlockFocus()
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
