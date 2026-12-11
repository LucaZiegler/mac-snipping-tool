import AppKit

enum ShapeKind: String, CaseIterable, Identifiable {
    case rectangle, ellipse, line, arrow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rectangle: return "Rechteck"
        case .ellipse: return "Ellipse"
        case .line: return "Gerade Linie"
        case .arrow: return "Pfeil"
        }
    }

    var symbol: String {
        switch self {
        case .rectangle: return "rectangle"
        case .ellipse: return "circle"
        case .line: return "line.diagonal"
        case .arrow: return "arrow.up.right"
        }
    }
}

/// One mark on the screenshot, in image point coordinates (top-left origin).
struct Annotation: Identifiable {
    enum Kind {
        case stroke(points: [CGPoint], color: NSColor, width: CGFloat, highlighter: Bool)
        case shape(kind: ShapeKind, from: CGPoint, to: CGPoint, stroke: NSColor, fill: NSColor?, width: CGFloat)
        case text(string: String, origin: CGPoint, color: NSColor, size: CGFloat)
        case redact(rect: CGRect)
    }

    var id = UUID()
    var kind: Kind

    var isRedaction: Bool {
        if case .redact = kind { return true }
        return false
    }

    func translated(dx: CGFloat, dy: CGFloat) -> Annotation {
        func t(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + dx, y: p.y + dy) }
        var copy = self
        switch kind {
        case let .stroke(points, color, width, hl):
            copy.kind = .stroke(points: points.map(t), color: color, width: width, highlighter: hl)
        case let .shape(k, from, to, stroke, fill, width):
            copy.kind = .shape(kind: k, from: t(from), to: t(to), stroke: stroke, fill: fill, width: width)
        case let .text(s, origin, color, size):
            copy.kind = .text(string: s, origin: t(origin), color: color, size: size)
        case let .redact(rect):
            copy.kind = .redact(rect: rect.offsetBy(dx: dx, dy: dy))
        }
        return copy
    }
}

struct EditorState {
    var image: CGImage
    var scale: CGFloat
    var items: [Annotation]

    var size: CGSize {
        CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
    }
}

enum Drawing {
    /// Draws a CGImage into a top-left-origin (flipped) context.
    static func drawImage(_ image: CGImage, in rect: CGRect, ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
        ctx.restoreGState()
    }

    static func smoothPath(_ pts: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        guard let first = pts.first else { return path }
        path.move(to: first)
        if pts.count == 1 {
            path.addLine(to: first)
            return path
        }
        if pts.count == 2 {
            path.addLine(to: pts[1])
            return path
        }
        for i in 1..<(pts.count - 1) {
            let mid = CGPoint(x: (pts[i].x + pts[i + 1].x) / 2, y: (pts[i].y + pts[i + 1].y) / 2)
            path.addQuadCurve(to: mid, control: pts[i])
        }
        path.addLine(to: pts[pts.count - 1])
        return path
    }

    static func textAttributes(color: NSColor, size: CGFloat) -> [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: size, weight: .regular), .foregroundColor: color]
    }

    static func textBounds(_ string: String, origin: CGPoint, size: CGFloat) -> CGRect {
        let s = NSAttributedString(string: string, attributes: textAttributes(color: .black, size: size))
        let b = s.boundingRect(with: CGSize(width: 10_000, height: 10_000), options: [.usesLineFragmentOrigin])
        return CGRect(origin: origin, size: CGSize(width: ceil(b.width) + 4, height: ceil(b.height)))
    }

    static func draw(_ a: Annotation, ctx: CGContext) {
        switch a.kind {
        case let .stroke(points, color, width, hl):
            ctx.saveGState()
            ctx.setLineWidth(width)
            ctx.setLineJoin(.round)
            ctx.setLineCap(hl ? .square : .round)
            if hl { ctx.setBlendMode(.multiply) }
            ctx.setStrokeColor(color.cgColor)
            ctx.addPath(smoothPath(points))
            ctx.strokePath()
            ctx.restoreGState()

        case let .shape(kind, from, to, stroke, fill, width):
            ctx.saveGState()
            ctx.setLineWidth(width)
            ctx.setLineJoin(.round)
            ctx.setLineCap(.round)
            ctx.setStrokeColor(stroke.cgColor)
            let r = CGRect(x: min(from.x, to.x), y: min(from.y, to.y), width: abs(to.x - from.x), height: abs(to.y - from.y))
            switch kind {
            case .rectangle, .ellipse:
                let path = kind == .rectangle ? CGPath(rect: r, transform: nil) : CGPath(ellipseIn: r, transform: nil)
                if let fill {
                    ctx.setFillColor(fill.cgColor)
                    ctx.addPath(path)
                    ctx.fillPath()
                }
                ctx.addPath(path)
                ctx.strokePath()
            case .line:
                ctx.move(to: from)
                ctx.addLine(to: to)
                ctx.strokePath()
            case .arrow:
                let angle = atan2(to.y - from.y, to.x - from.x)
                let len = hypot(to.x - from.x, to.y - from.y)
                let head = min(max(12, width * 3.5), len * 0.6)
                let base = CGPoint(x: to.x - cos(angle) * head * 0.8, y: to.y - sin(angle) * head * 0.8)
                ctx.move(to: from)
                ctx.addLine(to: base)
                ctx.strokePath()
                let left = CGPoint(x: to.x - cos(angle - .pi / 7) * head, y: to.y - sin(angle - .pi / 7) * head)
                let right = CGPoint(x: to.x - cos(angle + .pi / 7) * head, y: to.y - sin(angle + .pi / 7) * head)
                ctx.setFillColor(stroke.cgColor)
                ctx.move(to: to)
                ctx.addLine(to: left)
                ctx.addLine(to: right)
                ctx.closePath()
                ctx.drawPath(using: .fillStroke)
            }
            ctx.restoreGState()

        case let .text(string, origin, color, size):
            let ns = NSGraphicsContext(cgContext: ctx, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = ns
            (string as NSString).draw(with: CGRect(x: origin.x + 2, y: origin.y, width: 10_000, height: 10_000),
                                      options: [.usesLineFragmentOrigin],
                                      attributes: textAttributes(color: color, size: size))
            NSGraphicsContext.restoreGraphicsState()

        case let .redact(rect):
            ctx.saveGState()
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fill(rect)
            ctx.restoreGState()
        }
    }

    /// Final picture: screenshot plus all marks, at full pixel resolution.
    static func render(_ s: EditorState) -> CGImage? {
        if s.items.isEmpty { return s.image }
        let w = s.image.width, h = s.image.height
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: s.scale, y: -s.scale)
        drawImage(s.image, in: CGRect(origin: .zero, size: s.size), ctx: ctx)
        for a in s.items { draw(a, ctx: ctx) }
        return ctx.makeImage()
    }

    // MARK: Hit testing (eraser)

    static func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let len2 = dx * dx + dy * dy
        if len2 == 0 { return hypot(p.x - a.x, p.y - a.y) }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2))
        return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
    }

    static func hit(_ a: Annotation, _ p: CGPoint, tolerance: CGFloat) -> Bool {
        switch a.kind {
        case let .stroke(points, _, width, _):
            let t = width / 2 + tolerance
            if points.count == 1 { return hypot(p.x - points[0].x, p.y - points[0].y) <= t }
            for i in 1..<points.count where distance(p, points[i - 1], points[i]) <= t { return true }
            return false
        case let .shape(kind, from, to, _, fill, width):
            let t = width / 2 + tolerance
            let r = CGRect(x: min(from.x, to.x), y: min(from.y, to.y), width: abs(to.x - from.x), height: abs(to.y - from.y))
            switch kind {
            case .line, .arrow:
                return distance(p, from, to) <= t
            case .rectangle:
                if fill != nil && r.contains(p) { return true }
                let c = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
                         CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
                for i in 0..<4 where distance(p, c[i], c[(i + 1) % 4]) <= t { return true }
                return false
            case .ellipse:
                let rx = r.width / 2, ry = r.height / 2
                guard rx > 1, ry > 1 else { return distance(p, from, to) <= t }
                let d = hypot((p.x - r.midX) / rx, (p.y - r.midY) / ry)
                if fill != nil && d <= 1 { return true }
                return abs(d - 1) * min(rx, ry) <= t
            }
        case let .text(string, origin, _, size):
            return textBounds(string, origin: origin, size: size).insetBy(dx: -tolerance, dy: -tolerance).contains(p)
        case let .redact(rect):
            return rect.insetBy(dx: -tolerance, dy: -tolerance).contains(p)
        }
    }
}
