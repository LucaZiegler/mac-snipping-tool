import AppKit
import UniformTypeIdentifiers

enum ImageExport {
    static func pngData(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    static func jpegData(_ image: CGImage, quality: CGFloat = 0.92) -> Data? {
        guard let flat = flattened(image) else { return nil }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, flat, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    /// Puts the image on white (JPEG has no alpha).
    static func flattened(_ image: CGImage) -> CGImage? {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(rect)
        ctx.draw(image, in: rect)
        return ctx.makeImage()
    }

    static func copyToClipboard(_ image: CGImage, scale: CGFloat) {
        let rep = NSBitmapImageRep(cgImage: image)
        rep.size = NSSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
        let pb = NSPasteboard.general
        pb.clearContents()
        if let png = rep.representation(using: .png, properties: [:]) {
            pb.setData(png, forType: .png)
        }
        if let tiff = rep.tiffRepresentation {
            pb.setData(tiff, forType: .tiff)
        }
    }

    static func defaultFileName(ext: String = "png") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HHmmss"
        return "Screenshot \(f.string(from: Date())).\(ext)"
    }

    /// Saves into the screenshots folder, like Windows does with "Original-Screenshots automatisch speichern".
    static func autoSave(_ image: CGImage) -> URL? {
        let folder = AppSettings.shared.saveFolderURL
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var url = folder.appendingPathComponent(defaultFileName())
            var n = 2
            while FileManager.default.fileExists(atPath: url.path) {
                url = folder.appendingPathComponent(defaultFileName().replacingOccurrences(of: ".png", with: " (\(n)).png"))
                n += 1
            }
            guard let data = pngData(image) else { return nil }
            try data.write(to: url)
            return url
        } catch {
            NSLog("Snipping Tool: automatic save failed: \(error)")
            return nil
        }
    }

    static func addBorder(_ image: CGImage, color: NSColor, widthPx: CGFloat) -> CGImage {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        ctx.draw(image, in: rect)
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(widthPx)
        ctx.stroke(rect.insetBy(dx: widthPx / 2, dy: widthPx / 2))
        return ctx.makeImage() ?? image
    }

    static func loadImage(from url: URL) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }
}

/// Steps applied to every finished snip: outline, clipboard, automatic save.
enum SnipProcessor {
    static func process(_ result: SnipResult) -> SnipResult {
        let settings = AppSettings.shared
        var out = result
        if settings.addBorder {
            let color = NSColor(hex: InkPalette.pen[min(max(settings.borderColor, 0), InkPalette.pen.count - 1)])
            out.image = ImageExport.addBorder(out.image, color: color, widthPx: CGFloat(settings.borderWidth) * out.scale)
        }
        ImageExport.copyToClipboard(out.image, scale: out.scale)
        if settings.autoSave {
            out.savedURL = ImageExport.autoSave(out.image)
        }
        return out
    }
}
