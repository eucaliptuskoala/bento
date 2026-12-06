import Foundation
import Observation

@MainActor
@Observable
public final class ColorModel {
    public static let maxRecents = 8
    private static let recentsKey = "Bento.recentColors"

    public private(set) var current: BentoColor?
    public private(set) var recents: [BentoColor]

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        var seen = Set<String>()
        let stored = defaults.stringArray(forKey: Self.recentsKey) ?? []
        let colors = stored
            .compactMap { BentoColor(hex: $0) }
            .filter { seen.insert($0.hex).inserted }

        self.recents = Array(colors.prefix(Self.maxRecents))
        self.current = self.recents.first
    }

    public func select(_ color: BentoColor) {
        current = color
        recents.removeAll { $0 == color }
        recents.insert(color, at: 0)
        if recents.count > Self.maxRecents {
            recents.removeLast(recents.count - Self.maxRecents)
        }
        persist()
    }

    public func clearHistory() {
        recents.removeAll()
        persist()
    }

    private func persist() {
        defaults.set(recents.map(\.hex), forKey: Self.recentsKey)
    }
}
