import AppKit
import BentoCore
import UniformTypeIdentifiers

enum PaletteFileFormat: String, CaseIterable {
    case css, ase, png

    var title: String {
        switch self {
        case .css: return "CSS variables (.css)"
        case .ase: return "Adobe Swatch Exchange (.ase)"
        case .png: return "Swatch sheet (.png)"
        }
    }

    var filename: String { "Bento Palette.\(rawValue)" }

    var contentType: UTType {
        switch self {
        case .css, .ase: return UTType(filenameExtension: rawValue) ?? .data
        case .png: return .png
        }
    }

    @MainActor
    func write(_ entries: [ColorEntry], to url: URL) throws {
        guard !entries.isEmpty else { throw ExportError.emptyPalette }

        let data: Data
        switch self {
        case .css: data = Data(PaletteExport.css(entries).utf8)
        case .ase: data = PaletteExport.ase(entries)
        case .png: data = try Self.swatchSheet(entries)
        }
        try data.write(to: url, options: .atomic)
    }

    private enum ExportError: LocalizedError {
        case emptyPalette, pngEncoding

        var errorDescription: String? {
            switch self {
            case .emptyPalette: return L10n.t("Pick or pin a color before exporting.")
            case .pngEncoding: return L10n.t("Bento could not render the swatch sheet.")
            }
        }
    }

    @MainActor
    private static func swatchSheet(_ entries: [ColorEntry]) throws -> Data {
        let columns = 6
        let rows = (entries.count + columns - 1) / columns
        let margin = 24
        let gap = 12
        let tileWidth = 100
        let tileHeight = 96
        let header = 40
        let width = 2 * margin + columns * tileWidth + (columns - 1) * gap
        let height = 2 * margin + header + rows * tileHeight + (rows - 1) * gap
        let scale = 2

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil,
                width: width * scale,
                height: height * scale,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else { throw ExportError.pngEncoding }

        context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        context.setFillColor(BentoColor(red: 247, green: 245, blue: 239).nsColor.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

        let title = "Bento Palette" as NSString
        title.draw(at: NSPoint(x: margin, y: height - margin - 22), withAttributes: [
            .font: NSFont.systemFont(ofSize: 18, weight: .semibold),
            .foregroundColor: NSColor.black
        ])

        let truncate = NSMutableParagraphStyle()
        truncate.lineBreakMode = .byTruncatingTail
        let nameStyle: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: NSColor.black,
            .paragraphStyle: truncate
        ]
        let hexStyle: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: NSColor.darkGray
        ]

        for (index, entry) in entries.enumerated() {
            let x = margin + (index % columns) * (tileWidth + gap)
            let y = height - margin - header - (index / columns) * (tileHeight + gap) - tileHeight
            let swatch = CGRect(x: x, y: y + 34, width: tileWidth, height: tileHeight - 34)
            let path = CGPath(roundedRect: swatch, cornerWidth: 6, cornerHeight: 6, transform: nil)
            context.addPath(path)
            context.setFillColor(entry.color.nsColor.cgColor)
            context.fillPath()
            context.addPath(path)
            context.setStrokeColor(red: 0, green: 0, blue: 0, alpha: 0.17)
            context.setLineWidth(0.5)
            context.strokePath()

            if let name = entry.name {
                (name as NSString).draw(in: NSRect(x: x, y: y + 13, width: tileWidth, height: 17), withAttributes: nameStyle)
            }
            let hexY = entry.name == nil ? y + 13 : y
            (entry.color.hex as NSString).draw(at: NSPoint(x: x, y: hexY), withAttributes: hexStyle)
        }

        guard let image = context.makeImage(),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw ExportError.pngEncoding
        }
        return png
    }
}
