import SwiftUI

enum Typo {
    static let section = Font.system(size: 10, weight: .semibold)
    static let timer = Font.system(size: 46, weight: .ultraLight)
    static let body = Font.system(size: 13, weight: .regular)
    static let action = Font.system(size: 13, weight: .medium)
    static let small = Font.system(size: 11, weight: .regular)
    static let badge = Font.system(size: 10, weight: .medium)
    static let caption = Font.system(size: 11, weight: .regular)
    static let monoSmall = Font.system(size: 11, weight: .regular).monospacedDigit()
}
