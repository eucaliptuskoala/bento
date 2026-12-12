import AppKit
import BentoCore
import SwiftUI

extension BentoColor {
    init?(nsColor: NSColor) {
        guard let color = nsColor.usingColorSpace(.sRGB) else { return nil }
        self.init(
            srgbRed: Double(color.redComponent),
            green: Double(color.greenComponent),
            blue: Double(color.blueComponent)
        )
    }

    var swiftUIColor: Color {
        let rgb = srgb
        return Color(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    var nsColor: NSColor {
        let rgb = srgb
        return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }
}
