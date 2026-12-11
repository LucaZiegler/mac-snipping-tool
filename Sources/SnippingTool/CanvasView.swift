import AppKit
import SwiftUI
import Combine

/// Keeps the picture centered when it is smaller than the visible area.
final class CenteringClipView: NSClipView {
    override func constrainBoundsRect(_ proposedBounds: NSRect) -> NSRect {
        var rect = super.constrainBoundsRect(proposedBounds)
        guard let doc = documentView else { return rect }
        if rect.width > doc.frame.width { rect.origin.x = (doc.frame.width - rect.width) / 2 }
        if rect.height > doc.frame.height { rect.origin.y = (doc.frame.height - rect.height) / 2 }
        return rect
    }
}

struct CanvasRepresentable: NSViewRepresentable {
    let model: EditorModel

    func makeNSView(context: Context) -> NSScrollView {
        let sv = NSScrollView()
        sv.contentView = CenteringClipView()
        sv.contentView.drawsBackground = false
        sv.drawsBackground = false
        sv.hasVerticalScroller = true
        sv.hasHorizontalScroller = true
        sv.autohidesScrollers = true
        sv.scrollerStyle = .overlay
        sv.allowsMagnification = true
        sv.minMagnification = 0.1
        sv.maxMagnification = 4
        let canvas = CanvasView(model: model)
        sv.documentView = canvas
        model.scrollView = sv
        model.canvasView = canvas
        NotificationCenter.default.addObserver(forName: NSScrollView.didEndLiveMagnifyNotification, object: sv, queue: .main) { [weak model, weak sv] _ in
            guard let model, let sv else { return }
            model.zoom = sv.magnification
            model.canvasView?.needsDisplay = true
        }
        DispatchQueue.main.async { model.fitToWindow() }
        return sv
    }

    func updateNSView(_ sv: NSScrollView, context: Context) {
        (sv.documentView as? CanvasView)?.syncSize()
    }
}

final class CanvasView: NSView, NSTextFieldDelegate {
    private weak var model: EditorModel?
    private var bag = Set<AnyCancellable>()

    private enum CropHandle { case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left, move }

    private enum Interaction {
        case none
        case stroke(start: CGPoint)
        case shape(start: CGPoint)
        case erase(pre: EditorState, changed: Bool)
        case crop(handle: CropHandle, startRect: CGRect, startPoint: CGPoint)
        case ruler(startPoint: CGPoint, startCenter: CGPoint)
        case scanSelect(start: CGPoint)
    }

    private var interaction = Interaction.none
    private var points: [CGPoint] = []
    private var snapEdgeY: CGFloat?
    private var scanSelectRect: CGRect?
    private var textField: NSTextField?
    private var textOrigin: CGPoint = .zero

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(model: EditorModel) {
        self.model = model
        super.init(frame: .zero)
        model.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.syncSize()
                self.needsDisplay = true
                self.window?.invalidateCursorRects(for: self)
            }
        }.store(in: &bag)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func syncSize() {
        let size = model?.state?.size ?? .zero
        if frame.size != size { setFrameSize(size) }
    }

    func toolChanged() {
        window?.invalidateCursorRects(for: self)
        needsDisplay = true
    }

    private var mag: CGFloat { enclosingScrollView?.magnification ?? 1 }

    // MARK: Ruler geometry (screen-sized, independent of zoom)

    private var rulerThickness: CGFloat { 76 / mag }
    private var rulerLength: CGFloat { 5000 / mag }

    private func rulerContains(_ p: CGPoint) -> Bool {
        guard let m = model, m.rulerVisible else { return false }
        let l = m.ruler.toLocal(p)
        return abs(l.x) <= rulerLength / 2 && abs(l.y) <= rulerThickness / 2
    }

    /// Edge the pen snaps to when a stroke starts right next to the ruler.
    private func rulerSnapEdge(_ p: CGPoint, penWidth: CGFloat) -> CGFloat? {
        guard let m = model, m.rulerVisible else { return nil }
        let l = m.ruler.toLocal(p)
        guard abs(l.x) <= rulerLength / 2 else { return nil }
        let t = rulerThickness / 2, zone = 28 / mag, inner = 6 / mag
        if l.y <= -t + inner && l.y >= -t - zone { return -t - penWidth / 2 }
        if l.y >= t - inner && l.y <= t + zone { return t + penWidth / 2 }
        return nil
    }

    private func snapped(_ p: CGPoint) -> CGPoint {
        guard let y = snapEdgeY, let m = model else { return p }
        let l = m.ruler.toLocal(p)
        return m.ruler.toGlobal(CGPoint(x: l.x, y: y))
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let m = model, let s = m.state, let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.interpolationQuality = mag >= 2 ? .none : .high
        let full = CGRect(origin: .zero, size: s.size)
        Drawing.drawImage(s.image, in: full, ctx: ctx)
        ctx.saveGState()
        ctx.clip(to: full)
        for a in s.items { Drawing.draw(a, ctx: ctx) }
        if let d = m.draft { Drawing.draw(d, ctx: ctx) }
        ctx.restoreGState()
        if let scan = m.scan { drawScan(scan, ctx: ctx, full: full) }
        if m.rulerVisible { drawRuler(ctx) }
        if m.isCropping { drawCrop(ctx, full: full) }
    }

    private var isDark: Bool { effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }

    private func drawRuler(_ ctx: CGContext) {
        guard let m = model else { return }
        let T = rulerThickness, L = rulerLength, k = 1 / mag
        ctx.saveGState()
        ctx.concatenate(m.ruler.transform)
        let r = CGRect(x: -L / 2, y: -T / 2, width: L, height: T)
        ctx.setFillColor((isDark ? NSColor(white: 0.17, alpha: 0.88) : NSColor(white: 0.96, alpha: 0.88)).cgColor)
        ctx.fill(r)
        let ink = isDark ? NSColor(white: 1, alpha: 0.8) : NSColor(white: 0, alpha: 0.75)
        ctx.setStrokeColor(ink.withAlphaComponent(0.35).cgColor)
        ctx.setLineWidth(k)
        ctx.stroke(r)
        // millimetre ticks along the top edge
        let mm = 3.78 * k
        let count = Int(L / mm)
        ctx.setStrokeColor(ink.cgColor)
        let font = NSFont.systemFont(ofSize: 10 * k)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink]
        for i in 0...count {
            let x = -L / 2 + CGFloat(i) * mm
            let len: CGFloat = i % 10 == 0 ? 16 * k : (i % 5 == 0 ? 11 * k : 6 * k)
            ctx.move(to: CGPoint(x: x, y: -T / 2))
            ctx.addLine(to: CGPoint(x: x, y: -T / 2 + len))
            if i % 10 == 0 && i > 0 {
                let label = "\(i / 10)" as NSString
                let size = label.size(withAttributes: attrs)
                label.draw(at: CGPoint(x: x - size.width / 2, y: -T / 2 + 18 * k), withAttributes: attrs)
            }
        }
        ctx.strokePath()
        var deg = Int(m.ruler.angle.rounded()) % 360
        if deg < 0 { deg += 360 }
        let angle = "\(deg)°" as NSString
        let aAttrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15 * k, weight: .semibold), .foregroundColor: ink]
        let aSize = angle.size(withAttributes: aAttrs)
        angle.draw(at: CGPoint(x: -aSize.width / 2, y: T / 2 - aSize.height - 8 * k), withAttributes: aAttrs)
        ctx.restoreGState()
    }

    private func drawScan(_ scan: TextScan, ctx: CGContext, full: CGRect) {
        let k = 1 / mag
        ctx.saveGState()
        ctx.addRect(full)
        for l in scan.lines {
            ctx.addPath(CGPath(roundedRect: l.rect.insetBy(dx: -2 * k, dy: -2 * k), cornerWidth: 3 * k, cornerHeight: 3 * k, transform: nil))
        }
        ctx.setFillColor(NSColor.black.withAlphaComponent(scan.status == .scanning ? 0.2 : 0.45).cgColor)
        ctx.fillPath(using: .evenOdd)
        let accent = Palette.accentNS
        for l in scan.lines where scan.selected.contains(l.id) {
            ctx.setFillColor(accent.withAlphaComponent(0.35).cgColor)
            ctx.fill(l.rect.insetBy(dx: -2 * k, dy: -2 * k))
        }
        if let sel = scanSelectRect {
            ctx.setStrokeColor(accent.cgColor)
            ctx.setLineWidth(1.5 * k)
            ctx.setLineDash(phase: 0, lengths: [4 * k, 3 * k])
            ctx.stroke(sel)
        }
        ctx.restoreGState()
    }

    private func drawCrop(_ ctx: CGContext, full: CGRect) {
        guard let m = model else { return }
        let r = m.cropRect.standardized
        let k = 1 / mag
        ctx.saveGState()
        ctx.addRect(full)
        ctx.addRect(r)
        ctx.setFillColor(NSColor.black.withAlphaComponent(0.5).cgColor)
        ctx.fillPath(using: .evenOdd)
        ctx.setStrokeColor(NSColor.white.cgColor)
        ctx.setLineWidth(1 * k)
        ctx.stroke(r)
        // Windows-style corner brackets and edge bars
        let w = 4 * k, len = min(20 * k, r.width / 3, r.height / 3)
        ctx.setLineWidth(w)
        ctx.setLineCap(.round)
        let i = w / 2
        let corners: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: r.minX + i, y: r.minY + i), 1, 1),
            (CGPoint(x: r.maxX - i, y: r.minY + i), -1, 1),
            (CGPoint(x: r.maxX - i, y: r.maxY - i), -1, -1),
            (CGPoint(x: r.minX + i, y: r.maxY - i), 1, -1),
        ]
        for (c, dx, dy) in corners {
            ctx.move(to: CGPoint(x: c.x + dx * len, y: c.y))
            ctx.addLine(to: c)
            ctx.addLine(to: CGPoint(x: c.x, y: c.y + dy * len))
        }
        ctx.move(to: CGPoint(x: r.midX - len / 2, y: r.minY + i)); ctx.addLine(to: CGPoint(x: r.midX + len / 2, y: r.minY + i))
        ctx.move(to: CGPoint(x: r.midX - len / 2, y: r.maxY - i)); ctx.addLine(to: CGPoint(x: r.midX + len / 2, y: r.maxY - i))
        ctx.move(to: CGPoint(x: r.minX + i, y: r.midY - len / 2)); ctx.addLine(to: CGPoint(x: r.minX + i, y: r.midY + len / 2))
        ctx.move(to: CGPoint(x: r.maxX - i, y: r.midY - len / 2)); ctx.addLine(to: CGPoint(x: r.maxX - i, y: r.midY + len / 2))
        ctx.setShadow(offset: .zero, blur: 3 * k, color: NSColor.black.withAlphaComponent(0.5).cgColor)
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: Cursor

    override func resetCursorRects() {
        guard let m = model else { return }
        let cursor: NSCursor
        if m.isCropping { cursor = .arrow }
        else if m.scan != nil { cursor = .iBeam }
        else {
            switch m.tool {
            case .none: cursor = .arrow
            case .text: cursor = .iBeam
            default: cursor = .crosshair
            }
        }
        addCursorRect(visibleRect, cursor: cursor)
    }

    // MARK: Mouse

    private func location(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }

    override func mouseDown(with event: NSEvent) {
        guard let m = model, let s = m.state else { return }
        if m.flyout != nil { m.flyout = nil }
        window?.makeFirstResponder(self)
        let p = location(event)

        if m.isCropping {
            if let h = cropHandle(at: p) { interaction = .crop(handle: h, startRect: m.cropRect.standardized, startPoint: p) }
            return
        }
        if m.scan != nil {
            interaction = .scanSelect(start: p)
            scanSelectRect = CGRect(origin: p, size: .zero)
            return
        }

        let penWidth: CGFloat = m.tool == .highlighter ? CGFloat(m.settings.highlighterSize) : CGFloat(m.settings.penSize)
        if m.tool == .pen || m.tool == .highlighter, let edge = rulerSnapEdge(p, penWidth: penWidth) {
            snapEdgeY = edge
        } else {
            snapEdgeY = nil
            if rulerContains(p) {
                interaction = .ruler(startPoint: p, startCenter: m.ruler.center)
                return
            }
        }

        switch m.tool {
        case .pen, .highlighter:
            let hl = m.tool == .highlighter
            points = [snapped(p)]
            let color = hl ? InkPalette.highlighter(m.settings.highlighterColor) : InkPalette.pen(m.settings.penColor)
            m.draft = Annotation(kind: .stroke(points: points, color: color, width: penWidth, highlighter: hl))
            interaction = .stroke(start: p)
        case .shape:
            m.draft = shapeDraft(from: p, to: p, shift: false)
            interaction = .shape(start: p)
        case .eraser:
            interaction = .erase(pre: s, changed: false)
            erase(at: p)
        case .text:
            if textField != nil { commitTextEditing(); return }
            beginText(at: p)
        case .none:
            break
        }
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let m = model else { return }
        let p = location(event)
        switch interaction {
        case .stroke(let start):
            if event.modifierFlags.contains(.shift) {
                points = [snapped(start), snapped(p)]
            } else if let last = points.last, hypot(last.x - p.x, last.y - p.y) > 0.6 / mag {
                points.append(snapped(p))
            }
            if case let .stroke(_, color, width, hl)? = m.draft?.kind {
                m.draft = Annotation(kind: .stroke(points: points, color: color, width: width, highlighter: hl))
            }
        case .shape(let start):
            m.draft = shapeDraft(from: start, to: p, shift: event.modifierFlags.contains(.shift))
        case .erase:
            erase(at: p)
        case let .crop(handle, startRect, startPoint):
            m.cropRect = resizedCrop(handle: handle, start: startRect, delta: CGPoint(x: p.x - startPoint.x, y: p.y - startPoint.y))
        case let .ruler(startPoint, startCenter):
            m.ruler.center = CGPoint(x: startCenter.x + p.x - startPoint.x, y: startCenter.y + p.y - startPoint.y)
        case .scanSelect(let start):
            scanSelectRect = CGRect(x: min(start.x, p.x), y: min(start.y, p.y), width: abs(p.x - start.x), height: abs(p.y - start.y))
        case .none:
            break
        }
        autoscroll(with: event)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let m = model else { return }
        let p = location(event)
        switch interaction {
        case .stroke:
            if let d = m.draft { m.draft = nil; m.add(d) }
        case .shape(let start):
            let d = m.draft
            m.draft = nil
            if let d, hypot(p.x - start.x, p.y - start.y) >= 3 / mag { m.add(d) }
        case let .erase(pre, changed):
            if changed { m.endLive(from: pre) }
        case .scanSelect(let start):
            if var scan = m.scan {
                let rect = scanSelectRect ?? .zero
                if rect.width < 3 / mag && rect.height < 3 / mag {
                    scan.selected = Set(scan.lines.filter { $0.rect.insetBy(dx: -3, dy: -3).contains(start) }.map(\.id))
                } else {
                    scan.selected = Set(scan.lines.filter { $0.rect.intersects(rect) }.map(\.id))
                }
                m.scan = scan
            }
            scanSelectRect = nil
        default:
            break
        }
        interaction = .none
        snapEdgeY = nil
        needsDisplay = true
    }

    override func scrollWheel(with event: NSEvent) {
        guard let m = model else { return super.scrollWheel(with: event) }
        let p = convert(event.locationInWindow, from: nil)
        if m.rulerVisible, rulerContains(p) {
            let dy = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY * 0.25 : event.scrollingDeltaY
            m.ruler.angle = (m.ruler.angle + dy).truncatingRemainder(dividingBy: 360)
            needsDisplay = true
            return
        }
        if event.modifierFlags.contains(.command) {
            let factor = 1 + (event.hasPreciseScrollingDeltas ? event.scrollingDeltaY * 0.01 : event.scrollingDeltaY * 0.1)
            if let sv = enclosingScrollView {
                sv.setMagnification(min(max(sv.magnification * factor, 0.1), 4), centeredAt: p)
                m.zoom = sv.magnification
            }
            return
        }
        super.scrollWheel(with: event)
    }

    override func keyDown(with event: NSEvent) {
        guard let m = model else { return super.keyDown(with: event) }
        switch event.keyCode {
        case 36, 76: // return / enter
            if m.isCropping { m.applyCrop(); return }
        case 53: // esc
            m.handleEscape()
            return
        default:
            break
        }
        super.keyDown(with: event)
    }

    // MARK: Helpers

    private func shapeDraft(from a: CGPoint, to b: CGPoint, shift: Bool) -> Annotation? {
        guard let m = model else { return nil }
        let st = m.settings
        var end = b
        if shift {
            let dx = b.x - a.x, dy = b.y - a.y
            switch st.shapeKind {
            case .rectangle, .ellipse:
                let side = max(abs(dx), abs(dy))
                end = CGPoint(x: a.x + (dx < 0 ? -side : side), y: a.y + (dy < 0 ? -side : side))
            case .line, .arrow:
                let angle = (atan2(dy, dx) / (.pi / 4)).rounded() * (.pi / 4)
                let len = hypot(dx, dy)
                end = CGPoint(x: a.x + cos(angle) * len, y: a.y + sin(angle) * len)
            }
        }
        let fill: NSColor? = st.shapeFill >= 0 ? InkPalette.pen(st.shapeFill) : nil
        return Annotation(kind: .shape(kind: st.shapeKind, from: a, to: end, stroke: InkPalette.pen(st.shapeStroke),
                                       fill: fill, width: CGFloat(st.shapeWidth)))
    }

    private func erase(at p: CGPoint) {
        guard let m = model, var s = m.state, case let .erase(pre, changed) = interaction else { return }
        let before = s.items.count
        s.items.removeAll { Drawing.hit($0, p, tolerance: 6 / mag) }
        if s.items.count != before {
            m.setLive(s)
            interaction = .erase(pre: pre, changed: true)
        } else if !changed {
            interaction = .erase(pre: pre, changed: false)
        }
    }

    private func cropHandle(at p: CGPoint) -> CropHandle? {
        guard let m = model else { return nil }
        let r = m.cropRect.standardized
        let t = 14 / mag
        let nearL = abs(p.x - r.minX) <= t, nearR = abs(p.x - r.maxX) <= t
        let nearT = abs(p.y - r.minY) <= t, nearB = abs(p.y - r.maxY) <= t
        let inX = p.x >= r.minX - t && p.x <= r.maxX + t
        let inY = p.y >= r.minY - t && p.y <= r.maxY + t
        if nearL && nearT { return .topLeft }
        if nearR && nearT { return .topRight }
        if nearR && nearB { return .bottomRight }
        if nearL && nearB { return .bottomLeft }
        if nearT && inX { return .top }
        if nearB && inX { return .bottom }
        if nearL && inY { return .left }
        if nearR && inY { return .right }
        if r.contains(p) { return .move }
        return nil
    }

    private func resizedCrop(handle: CropHandle, start: CGRect, delta d: CGPoint) -> CGRect {
        guard let s = model?.state else { return start }
        let bounds = CGRect(origin: .zero, size: s.size)
        let minSize: CGFloat = 8
        var minX = start.minX, minY = start.minY, maxX = start.maxX, maxY = start.maxY
        switch handle {
        case .move:
            let dx = min(max(d.x, -start.minX), bounds.maxX - start.maxX)
            let dy = min(max(d.y, -start.minY), bounds.maxY - start.maxY)
            return start.offsetBy(dx: dx, dy: dy)
        case .topLeft: minX += d.x; minY += d.y
        case .top: minY += d.y
        case .topRight: maxX += d.x; minY += d.y
        case .right: maxX += d.x
        case .bottomRight: maxX += d.x; maxY += d.y
        case .bottom: maxY += d.y
        case .bottomLeft: minX += d.x; maxY += d.y
        case .left: minX += d.x
        }
        minX = min(max(minX, 0), maxX - minSize)
        minY = min(max(minY, 0), maxY - minSize)
        maxX = max(min(maxX, bounds.maxX), minX + minSize)
        maxY = max(min(maxY, bounds.maxY), minY + minSize)
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    // MARK: Text tool

    private func beginText(at p: CGPoint) {
        guard let m = model else { return }
        let size = CGFloat(m.settings.textSize)
        let field = NSTextField(string: "")
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont.systemFont(ofSize: size)
        field.textColor = InkPalette.pen(m.settings.textColor)
        field.delegate = self
        field.wantsLayer = true
        field.layer?.borderColor = Palette.accentNS.cgColor
        field.layer?.borderWidth = 1
        field.placeholderString = "Text hinzufügen"
        textOrigin = CGPoint(x: p.x, y: p.y - size * 0.6)
        field.frame = CGRect(x: textOrigin.x, y: textOrigin.y, width: max(160, size * 6), height: ceil(size * 1.35))
        addSubview(field)
        textField = field
        window?.makeFirstResponder(field)
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let field = textField, let font = field.font else { return }
        let w = Drawing.textBounds(field.stringValue, origin: .zero, size: font.pointSize).width + 24
        field.frame.size.width = max(160, w)
    }

    func controlTextDidEndEditing(_ obj: Notification) { commitTextEditing() }

    func commitTextEditing() {
        guard let field = textField, let m = model else { return }
        textField = nil
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let size = field.font?.pointSize ?? 24
        let color = field.textColor ?? .black
        field.delegate = nil
        field.removeFromSuperview()
        if !text.isEmpty {
            m.add(Annotation(kind: .text(string: text, origin: textOrigin, color: color, size: size)))
        }
        window?.makeFirstResponder(self)
    }
}
