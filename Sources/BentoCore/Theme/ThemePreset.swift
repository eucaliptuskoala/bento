import Foundation

public enum ThemeScheme: String, CaseIterable, Sendable {
    case light
    case dark
}

/// One semantic color in an sRGB theme palette.
public struct ThemeColor: Hashable, Sendable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public init(hex: UInt32) {
        self.red = UInt8((hex >> 16) & 0xFF)
        self.green = UInt8((hex >> 8) & 0xFF)
        self.blue = UInt8(hex & 0xFF)
    }

    public var hexString: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    /// WCAG 2.2 relative luminance for sRGB.
    public var relativeLuminance: Double {
        func linear(_ channel: UInt8) -> Double {
            let value = Double(channel) / 255
            return value <= 0.03928
                ? value / 12.92
                : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red)
            + 0.7152 * linear(green)
            + 0.0722 * linear(blue)
    }

    /// WCAG 2.2 contrast ratio between two opaque sRGB colors.
    public func contrastRatio(with other: ThemeColor) -> Double {
        let a = relativeLuminance
        let b = other.relativeLuminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

public enum ThemeToken: String, CaseIterable, Sendable {
    case paper
    case card
    case ink
    case secondary
    case hairline
    case selection
    case accent
    case success
}

public struct ThemePalette: Equatable, Sendable {
    public let paper: ThemeColor
    public let card: ThemeColor
    public let ink: ThemeColor
    public let secondary: ThemeColor
    public let hairline: ThemeColor
    public let selection: ThemeColor
    public let accent: ThemeColor
    public let success: ThemeColor

    public init(
        paper: ThemeColor,
        card: ThemeColor,
        ink: ThemeColor,
        secondary: ThemeColor,
        hairline: ThemeColor,
        selection: ThemeColor,
        accent: ThemeColor,
        success: ThemeColor
    ) {
        self.paper = paper
        self.card = card
        self.ink = ink
        self.secondary = secondary
        self.hairline = hairline
        self.selection = selection
        self.accent = accent
        self.success = success
    }

    public subscript(token: ThemeToken) -> ThemeColor {
        switch token {
        case .paper: return paper
        case .card: return card
        case .ink: return ink
        case .secondary: return secondary
        case .hairline: return hairline
        case .selection: return selection
        case .accent: return accent
        case .success: return success
        }
    }
}

/// Attribution for a preset inspired by an existing theme.
public struct ThemeCredit: Equatable, Sendable {
    public let author: String
    public let license: String
    public let url: URL

    public init(author: String, license: String, url: URL) {
        self.author = author
        self.license = license
        self.url = url
    }
}

/// Curated first-party Bento theme presets. Each preset defines an explicit
/// light and dark palette; surfaces (`card`, `selection`, `hairline`) are
/// authored per preset so contrast stays predictable across both schemes.
public enum ThemePreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case paper
    case ember
    case catppuccin
    case everforest
    case solarized
    case tokyoNight = "tokyo-night"
    case nord

    public var id: String { rawValue }

    /// Paper and Ember are original Bento palettes; the rest credit upstream.
    public var isOriginal: Bool {
        self == .paper || self == .ember
    }

    /// Upstream attribution, checked against each project's repository.
    public var credit: ThemeCredit? {
        switch self {
        case .paper, .ember:
            return nil
        case .catppuccin:
            return ThemeCredit(
                author: "Catppuccin contributors",
                license: "MIT License",
                url: URL(string: "https://github.com/catppuccin/catppuccin")!
            )
        case .everforest:
            return ThemeCredit(
                author: "sainnhe",
                license: "MIT License",
                url: URL(string: "https://github.com/sainnhe/everforest")!
            )
        case .solarized:
            return ThemeCredit(
                author: "Ethan Schoonover",
                license: "MIT License",
                url: URL(string: "https://github.com/altercation/solarized")!
            )
        case .tokyoNight:
            return ThemeCredit(
                author: "enkia",
                license: "MIT License",
                url: URL(string: "https://github.com/tokyo-night/tokyo-night-vscode-theme")!
            )
        case .nord:
            return ThemeCredit(
                author: "Arctic Ice Studio",
                license: "MIT License",
                url: URL(string: "https://github.com/nordtheme/nord")!
            )
        }
    }

    /// Preset names stay in English in every language.
    public var title: String {
        switch self {
        case .paper: return "Paper"
        case .ember: return "Ember"
        case .catppuccin: return "Catppuccin"
        case .everforest: return "Everforest"
        case .solarized: return "Solarized"
        case .tokyoNight: return "Tokyo Night"
        case .nord: return "Nord"
        }
    }

    public func palette(for scheme: ThemeScheme) -> ThemePalette {
        switch scheme {
        case .light: return light
        case .dark: return dark
        }
    }

    public var light: ThemePalette {
        switch self {
        case .paper:
            return makePalette(
                paper: 0xF7F5EF, card: 0xFFFFFF, ink: 0x1D1B18, secondary: 0x7C766B,
                hairline: 0xE4DFD4, selection: 0xEFEAE0, accent: 0xC24A25, success: 0x4F6F4A
            )
        case .ember:
            return makePalette(
                paper: 0xFBF3E6, card: 0xFFFAF2, ink: 0x2A1B12, secondary: 0x7B6656,
                hairline: 0xEAD9C6, selection: 0xF2E5D4, accent: 0xB3471F, success: 0x5E7040
            )
        case .catppuccin:
            return makePalette(
                paper: 0xEFF1F5, card: 0xFFFFFF, ink: 0x3E425B, secondary: 0x64677E,
                hairline: 0xCCD0DA, selection: 0xE6E9EF, accent: 0x8839EF, success: 0x2E7D22
            )
        case .everforest:
            return makePalette(
                paper: 0xFDF6E3, card: 0xFFFBF0, ink: 0x3F4B52, secondary: 0x647169,
                hairline: 0xE6DEC9, selection: 0xEFEBD4, accent: 0xB0522C, success: 0x637800
            )
        case .solarized:
            return makePalette(
                paper: 0xFDF6E3, card: 0xFFFBF0, ink: 0x2F3E44, secondary: 0x586B72,
                hairline: 0xE1D9C3, selection: 0xEEE8D5, accent: 0xB84A18, success: 0x5C7000
            )
        case .tokyoNight:
            return makePalette(
                paper: 0xE1E2E7, card: 0xF4F5F9, ink: 0x2E3550, secondary: 0x5A627A,
                hairline: 0xC8CAD3, selection: 0xD6D8E0, accent: 0x2F5FC4, success: 0x487232
            )
        case .nord:
            return makePalette(
                paper: 0xECEFF4, card: 0xF8F9FB, ink: 0x2E3440, secondary: 0x556172,
                hairline: 0xD6DAE3, selection: 0xDCE1EB, accent: 0x4C6E9C, success: 0x4F7A55
            )
        }
    }

    public var dark: ThemePalette {
        switch self {
        case .paper:
            return makePalette(
                paper: 0x171614, card: 0x1E1D1B, ink: 0xF3F0E9, secondary: 0x9A9388,
                hairline: 0x2B2925, selection: 0x242220, accent: 0xFF7A4D, success: 0x93B78C
            )
        case .ember:
            return makePalette(
                paper: 0x1C1410, card: 0x261C16, ink: 0xF4E8DA, secondary: 0xA99380,
                hairline: 0x3A2C22, selection: 0x2E231B, accent: 0xFF8A57, success: 0x9FBA84
            )
        case .catppuccin:
            return makePalette(
                paper: 0x1E1E2E, card: 0x25253A, ink: 0xCDD6F4, secondary: 0xA6ADC8,
                hairline: 0x3B3D55, selection: 0x313244, accent: 0xCBA6F7, success: 0xA6E3A1
            )
        case .everforest:
            return makePalette(
                paper: 0x2D353B, card: 0x343F44, ink: 0xE0D6BE, secondary: 0xA6B0A4,
                hairline: 0x475258, selection: 0x313C42, accent: 0xE69875, success: 0xA7C080
            )
        case .solarized:
            return makePalette(
                paper: 0x002B36, card: 0x073642, ink: 0xF0EDE3, secondary: 0x93A1A1,
                hairline: 0x174652, selection: 0x0B3A46, accent: 0xE8915A, success: 0x9DBF4A
            )
        case .tokyoNight:
            return makePalette(
                paper: 0x1A1B26, card: 0x24283B, ink: 0xC0CAF5, secondary: 0x9AA5CE,
                hairline: 0x2F334D, selection: 0x292E42, accent: 0x7AA2F7, success: 0x9ECE6A
            )
        case .nord:
            return makePalette(
                paper: 0x2E3440, card: 0x3B4252, ink: 0xECEFF4, secondary: 0xB5BFCC,
                hairline: 0x434C5E, selection: 0x434C5E, accent: 0x88C0D0, success: 0xA3BE8C
            )
        }
    }
}

private func makePalette(
    paper: UInt32,
    card: UInt32,
    ink: UInt32,
    secondary: UInt32,
    hairline: UInt32,
    selection: UInt32,
    accent: UInt32,
    success: UInt32
) -> ThemePalette {
    ThemePalette(
        paper: ThemeColor(hex: paper),
        card: ThemeColor(hex: card),
        ink: ThemeColor(hex: ink),
        secondary: ThemeColor(hex: secondary),
        hairline: ThemeColor(hex: hairline),
        selection: ThemeColor(hex: selection),
        accent: ThemeColor(hex: accent),
        success: ThemeColor(hex: success)
    )
}
