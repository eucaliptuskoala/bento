import AppKit
import SwiftUI

enum Palette {
    /// Native follows the popover's Liquid Glass surface; bento paints paper.
    static var paper: Color {
        switch Theme.style {
        case .native:
            return .clear
        case .bento:
            return dynamic(light: 0xF7F5EF, dark: 0x171614)
        }
    }

    static var ink: Color {
        themed(native: .labelColor, light: 0x1D1B18, dark: 0xF3F0E9)
    }

    static var secondary: Color {
        themed(native: .secondaryLabelColor, light: 0x7C766B, dark: 0x9A9388)
    }

    static var hairline: Color {
        themed(native: .separatorColor, light: 0xE4DFD4, dark: 0x2B2925)
    }

    /// Neutral dimming layer drawn over the system glass in the macOS
    /// appearance. Light mode keeps a lower ceiling so semantic label colors
    /// retain contrast; dark mode can absorb more darkening.
    static var glassDimming: Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(
                srgbRed: 0,
                green: 0,
                blue: 0,
                alpha: isDark ? 0.55 : 0.35
            )
        })
    }

    /// Translucent in native so cards read as glass instead of opaque tiles.
    static var card: Color {
        switch Theme.style {
        case .native:
            return Color(nsColor: .controlBackgroundColor).opacity(0.35)
        case .bento:
            return dynamic(light: 0xFFFFFF, dark: 0x1E1D1B)
        }
    }

    static var selection: Color {
        themed(
            native: .unemphasizedSelectedContentBackgroundColor,
            light: 0xEFEAE0,
            dark: 0x242220
        )
    }

    static var persimmon: Color {
        themed(native: .controlAccentColor, light: 0xC24A25, dark: 0xFF7A4D)
    }

    static var matcha: Color {
        themed(native: .systemGreen, light: 0x4F6F4A, dark: 0x93B78C)
    }

    private static func themed(native: NSColor, light: UInt32, dark: UInt32) -> Color {
        switch Theme.style {
        case .native:
            return Color(nsColor: native)
        case .bento:
            return dynamic(light: light, dark: dark)
        }
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(rgb: isDark ? dark : light)
        })
    }
}

private extension NSColor {
    convenience init(rgb: UInt32) {
        self.init(
            srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
