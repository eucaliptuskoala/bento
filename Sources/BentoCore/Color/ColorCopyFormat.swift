import Foundation

public enum ColorCopyFormat: String, CaseIterable {
    case hex = "HEX"
    case rgb = "RGB"
    case hsl = "HSL"
    case swiftUI = "SwiftUI"
    case nsColor = "NSColor"

    public func text(for color: BentoColor) -> String {
        switch self {
        case .hex: return color.hex
        case .rgb: return color.rgbText
        case .hsl: return color.hslText
        case .swiftUI, .nsColor:
            let rgb = color.srgb
            let channels = String(
                format: "%.4f, green: %.4f, blue: %.4f",
                locale: Locale(identifier: "en_US_POSIX"),
                rgb.red, rgb.green, rgb.blue
            )
            if self == .swiftUI {
                return "Color(.sRGB, red: \(channels), opacity: 1)"
            }
            return "NSColor(srgbRed: \(channels), alpha: 1)"
        }
    }
}
