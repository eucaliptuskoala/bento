import AppKit

@MainActor
enum StatusIcon {
    static func image(tint: NSColor = .black, scale: CGFloat = 2) -> NSImage {
        let size = NSSize(width: 16, height: 14)
        let image = NSImage(size: size)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width * scale),
            pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return image
        }

        rep.size = size
        image.addRepresentation(rep)

        guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return image }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context

        tint.setStroke()
        let outer = NSBezierPath(
            roundedRect: NSRect(x: 1, y: 1, width: 14, height: 12),
            xRadius: 2.6,
            yRadius: 2.6
        )
        outer.lineWidth = 1.2
        outer.stroke()

        let divider = NSBezierPath()
        divider.move(to: NSPoint(x: 8.4, y: 1.4))
        divider.line(to: NSPoint(x: 8.4, y: 12.6))
        divider.lineWidth = 1.2
        divider.stroke()

        let shelf = NSBezierPath()
        shelf.move(to: NSPoint(x: 8.8, y: 7))
        shelf.line(to: NSPoint(x: 14.6, y: 7))
        shelf.lineWidth = 1.2
        shelf.stroke()

        NSGraphicsContext.restoreGraphicsState()

        image.isTemplate = true
        return image
    }
}

@MainActor
enum StatusPill {
    static func image(
        text: String,
        dimmed: Bool,
        appearance: NSAppearance,
        scale: CGFloat = 2
    ) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white.withAlphaComponent(dimmed ? 0.55 : 1)
        ]
        let textSize = (text as NSString).size(withAttributes: attributes)
        let height: CGFloat = 18
        let width = max(38, ceil(textSize.width) + 14)

        let image = NSImage(size: NSSize(width: width, height: height))
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(ceil(width * scale)),
            pixelsHigh: Int(ceil(height * scale)),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return image
        }

        rep.size = NSSize(width: width, height: height)
        image.addRepresentation(rep)

        guard let context = NSGraphicsContext(bitmapImageRep: rep) else {
            return image
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context

        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let background = isDark
            ? NSColor(calibratedWhite: 0.16, alpha: 1)
            : NSColor(calibratedWhite: 0.10, alpha: 1)

        background.setFill()
        NSBezierPath(
            roundedRect: NSRect(x: 0, y: 0, width: width, height: height),
            xRadius: 9,
            yRadius: 9
        ).fill()

        if isDark {
            NSColor(calibratedWhite: 1, alpha: 0.12).setStroke()
            let border = NSBezierPath(
                roundedRect: NSRect(x: 0.25, y: 0.25, width: width - 0.5, height: height - 0.5),
                xRadius: 8.75,
                yRadius: 8.75
            )
            border.lineWidth = 0.5
            border.stroke()
        }

        let origin = NSPoint(
            x: (width - textSize.width) / 2,
            y: (height - textSize.height) / 2 + 0.5
        )
        (text as NSString).draw(at: origin, withAttributes: attributes)

        NSGraphicsContext.restoreGraphicsState()

        image.isTemplate = false
        return image
    }
}
