import AppKit
import BentoCore
import SwiftUI

enum Palette {
    /// Native follows the popover's Liquid Glass surface; bento paints the
    /// paper token of the selected preset.
    static var paper: Color {
        switch Theme.style {
        case .native:
            return .clear
        case .bento:
            return bento(\.paper)
        }
    }

    static var ink: Color {
        themed(native: .labelColor, token: \.ink)
    }

    static var secondary: Color {
        themed(native: .secondaryLabelColor, token: \.secondary)
    }

    static var hairline: Color {
        themed(native: .separatorColor, token: \.hairline)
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
            return bento(\.card)
        }
    }

    static var selection: Color {
        themed(
            native: .unemphasizedSelectedContentBackgroundColor,
            token: \.selection
        )
    }

    static var accent: Color {
        themed(native: .controlAccentColor, token: \.accent)
    }

    static var success: Color {
        themed(native: .systemGreen, token: \.success)
    }

    private static func themed(
        native: NSColor,
        token: KeyPath<ThemePalette, ThemeColor>
    ) -> Color {
        switch Theme.style {
        case .native:
            return Color(nsColor: native)
        case .bento:
            return bento(token)
        }
    }

    private static func bento(_ token: KeyPath<ThemePalette, ThemeColor>) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let scheme: ThemeScheme = isDark ? .dark : .light
            return Theme.preset.palette(for: scheme)[keyPath: token].nsColor
        })
    }
}

extension ThemeColor {
    var nsColor: NSColor {
        NSColor(
            srgbRed: CGFloat(red) / 255,
            green: CGFloat(green) / 255,
            blue: CGFloat(blue) / 255,
            alpha: 1
        )
    }
}
