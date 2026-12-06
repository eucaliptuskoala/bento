import Foundation

/// A screen color stored as 8-bit sRGB components.
///
/// Keeping the components at display precision makes hex formatting,
/// persistence and history de-duplication deterministic.
public struct BentoColor: Equatable, Hashable, Sendable {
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

    /// Hue in degrees (0..<360), saturation and lightness as 0...1.
    public var hsl: (hue: Double, saturation: Double, lightness: Double) {
        let r = Double(red) / 255
        let g = Double(green) / 255
        let b = Double(blue) / 255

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
        let luminance = relativeLuminance
        let whiteContrast = 1.05 / (luminance + 0.05)
        let blackContrast = (luminance + 0.05) / 0.05
        return blackContrast > whiteContrast
    }

    private var relativeLuminance: Double {
        let channels = [red, green, blue].map { component -> Double in
            let value = Double(component) / 255
            return value <= 0.04045
                ? value / 12.92
                : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
    }

    private static func byte(_ value: Double) -> UInt8 {
        UInt8((min(max(value, 0), 1) * 255).rounded())
    }
}
