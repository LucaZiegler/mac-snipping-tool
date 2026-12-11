import AppKit
import Vision

struct TextLine: Identifiable {
    let id = UUID()
    let text: String
    /// Image point coordinates, top-left origin.
    let rect: CGRect
    let candidate: VNRecognizedText
    let imageSize: CGSize

    func rect(for range: Range<String.Index>) -> CGRect? {
        guard let box = try? candidate.boundingBox(for: range)?.boundingBox else { return nil }
        return CGRect(x: box.minX * imageSize.width, y: (1 - box.maxY) * imageSize.height,
                      width: box.width * imageSize.width, height: box.height * imageSize.height)
    }
}

struct TextScan {
    enum Status { case scanning, done, empty }
    var status: Status
    var lines: [TextLine] = []
    var selected: Set<UUID> = []

    var selectedText: String {
        lines.filter { selected.contains($0.id) }.map(\.text).joined(separator: "\n")
    }

    var allText: String { lines.map(\.text).joined(separator: "\n") }
}

enum TextRecognizer {
    static func recognize(_ image: CGImage, scale: CGFloat, completion: @escaping ([TextLine]) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["de-DE", "en-US"]
            request.automaticallyDetectsLanguage = true
            let handler = VNImageRequestHandler(cgImage: image, options: [:])
            try? handler.perform([request])
            let size = CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
            let lines: [TextLine] = (request.results ?? []).compactMap { obs in
                guard let cand = obs.topCandidates(1).first else { return nil }
                let b = obs.boundingBox
                let r = CGRect(x: b.minX * size.width, y: (1 - b.maxY) * size.height,
                               width: b.width * size.width, height: b.height * size.height)
                return TextLine(text: cand.string, rect: r, candidate: cand, imageSize: size)
            }
            DispatchQueue.main.async { completion(lines) }
        }
    }

    static let emailRegex = try! NSRegularExpression(pattern: "[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}",
                                                     options: [.caseInsensitive])
    static let phoneRegex = try! NSRegularExpression(pattern: "(?:\\+|\\b)\\d[\\d ()/.\\-]{6,}\\d\\b")

    static func matches(_ regex: NSRegularExpression, in lines: [TextLine]) -> [CGRect] {
        var rects: [CGRect] = []
        for line in lines {
            let ns = line.text as NSString
            for m in regex.matches(in: line.text, range: NSRange(location: 0, length: ns.length)) {
                guard let range = Range(m.range, in: line.text), let r = line.rect(for: range) else { continue }
                rects.append(r.insetBy(dx: -2, dy: -2))
            }
        }
        return rects
    }
}

/// "Textextraktor": select an area anywhere on screen, its text lands in the clipboard.
enum TextExtractor {
    static func run() {
        guard !SnipCoordinator.shared.isActive else { return }
        let front = NSWorkspace.shared.frontmostApplication
        let previous = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
        SnipCoordinator.shared.start(mode: .rectangle, delay: 0, hiding: [], purpose: .textExtractor) { result in
            previous?.activate()
            guard let r = result else { return }
            TextRecognizer.recognize(r.image, scale: r.scale) { lines in
                let text = lines.map(\.text).joined(separator: "\n")
                if text.isEmpty {
                    Toast.showText("Es wurde kein Text erkannt", subtitle: "Wählen Sie erneut einen Bereich aus.")
                } else {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    Toast.showText("Text kopiert", subtitle: text.count > 140 ? String(text.prefix(140)) + " …" : text)
                }
            }
        }
    }
}
