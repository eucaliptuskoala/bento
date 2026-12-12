import Foundation

/// A screen color stored as 8-bit sRGB components.
///
/// Keeping the components at display precision makes hex formatting,
/// persistence and history de-duplication deterministic.
public struct BentoColor: Hashable, Codable, Sendable {
    public static let black = BentoColor(red: 0, green: 0, blue: 0)
    public static let white = BentoColor(red: 255, green: 255, blue: 255)

    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public init(srgbRed: Double, green: Double, blue: Double) {
        self.init(
            red: Self.byte(srgbRed),
            green: Self.byte(green),
            blue: Self.byte(blue)
        )
    }

    /// Hue is measured in degrees; saturation and lightness are in 0...1.
    public init(hue: Double, saturation: Double, lightness: Double) {
        let wrappedHue = hue.isFinite ? hue.truncatingRemainder(dividingBy: 360) : 0
        let sector = (wrappedHue < 0 ? wrappedHue + 360 : wrappedHue) / 60
        let saturation = Self.unit(saturation)
        let lightness = Self.unit(lightness)
        let chroma = (1 - abs(2 * lightness - 1)) * saturation
        let secondary = chroma * (1 - abs(sector.truncatingRemainder(dividingBy: 2) - 1))
        let offset = lightness - chroma / 2

        let rgb: (Double, Double, Double)
        switch sector {
        case 0..<1: rgb = (chroma, secondary, 0)
        case 1..<2: rgb = (secondary, chroma, 0)
        case 2..<3: rgb = (0, chroma, secondary)
        case 3..<4: rgb = (0, secondary, chroma)
        case 4..<5: rgb = (secondary, 0, chroma)
        default: rgb = (chroma, 0, secondary)
        }
        self.init(srgbRed: rgb.0 + offset, green: rgb.1 + offset, blue: rgb.2 + offset)
    }

    /// Accepts `#RGB`, `RRGGBB`, surrounding whitespace and either case.
    public init?(hex raw: String) {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if text.hasPrefix("#") {
            text.removeFirst()
        }
        guard text.count == 3 || text.count == 6,
              text.allSatisfy(\.isHexDigit) else {
            return nil
        }
        if text.count == 3 {
            text = text.map { "\($0)\($0)" }.joined()
        }
        guard let value = UInt32(text, radix: 16) else { return nil }
        self.init(
            red: UInt8((value >> 16) & 0xFF),
            green: UInt8((value >> 8) & 0xFF),
            blue: UInt8(value & 0xFF)
        )
    }

    public var hex: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    public var rgbText: String {
        "rgb(\(red), \(green), \(blue))"
    }

    public var hslText: String {
        let value = hsl
        let hue = Int(value.hue.rounded()) % 360
        let saturation = Int((value.saturation * 100).rounded())
        let lightness = Int((value.lightness * 100).rounded())
        return "hsl(\(hue), \(saturation)%, \(lightness)%)"
    }

    public var srgb: (red: Double, green: Double, blue: Double) {
        (Double(red) / 255, Double(green) / 255, Double(blue) / 255)
    }

    /// Hue in degrees (0..<360), saturation and lightness as 0...1.
    public var hsl: (hue: Double, saturation: Double, lightness: Double) {
        let (r, g, b) = srgb

        let maximum = max(r, g, b)
        let minimum = min(r, g, b)
        let delta = maximum - minimum
        let lightness = (maximum + minimum) / 2

        guard delta > 0 else {
            return (0, 0, lightness)
        }

        var hue: Double
        if maximum == r {
            hue = 60 * ((g - b) / delta)
        } else if maximum == g {
            hue = 60 * (((b - r) / delta) + 2)
        } else {
            hue = 60 * (((r - g) / delta) + 4)
        }
        if hue < 0 {
            hue += 360
        }

        let saturation = delta / (1 - abs(2 * lightness - 1))
        return (hue, saturation, lightness)
    }

    /// True when dark text has more contrast against this color than white text.
    public var prefersDarkForeground: Bool {
        contrastRatio(with: .black) > contrastRatio(with: .white)
    }

    /// WCAG 2.2 relative luminance of an opaque sRGB color.
    public var relativeLuminance: Double {
        let (r, g, b) = srgb
        func linear(_ value: Double) -> Double {
            return value <= 0.04045
                ? value / 12.92
                : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    public func contrastRatio(with other: BentoColor) -> Double {
        let first = relativeLuminance
        let second = other.relativeLuminance
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    private static func byte(_ value: Double) -> UInt8 {
        UInt8((unit(value) * 255).rounded())
    }

    private static func unit(_ value: Double) -> Double {
        value.isNaN ? 0 : min(max(value, 0), 1)
    }
}
