import SwiftUI

enum Typo {
    static var section: Font {
        isNative ? .system(size: 11, weight: .semibold) : .system(size: 10, weight: .semibold)
    }

    static var sectionTracking: CGFloat {
        isNative ? 0.4 : 1.0
    }

    static var timer: Font {
        isNative
            ? .system(size: 44, weight: .regular).monospacedDigit()
            : .system(size: 46, weight: .ultraLight)
    }

    static var presetValue: Font {
        .system(size: 20, weight: isNative ? .medium : .semibold).monospacedDigit()
    }

    static let body = Font.system(size: 13, weight: .regular)
    static let action = Font.system(size: 13, weight: .medium)
    static let small = Font.system(size: 11, weight: .regular)
    static let badge = Font.system(size: 10, weight: .medium)
    static let caption = Font.system(size: 11, weight: .regular)
    static let monoSmall = Font.system(size: 11, weight: .regular).monospacedDigit()

    private static var isNative: Bool {
        Theme.style == .native
    }
}
