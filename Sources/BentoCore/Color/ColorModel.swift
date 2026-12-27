import Foundation
import Observation

@MainActor
@Observable
public final class ColorModel {
    public static let maxRecents = 24
    public static let maxPinned = 16
    private static let libraryKey = "Bento.colorLibrary.v1"
    private static let legacyKey = "Bento.recentColors"

    public var current: BentoColor? { library.current }
    public var pinned: [ColorEntry] { library.pinned }
    public var recents: [ColorEntry] { library.recents }

    public var exportEntries: [ColorEntry] {
        if !pinned.isEmpty { return pinned }
        if !recents.isEmpty { return recents }
        return current.map { [ColorEntry(color: $0)] } ?? []
    }

    private struct Library: Codable, Equatable {
        var current: BentoColor?
        var pinned: [ColorEntry] = []
        var recents: [ColorEntry] = []
    }

    private var library: Library
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let data = defaults.data(forKey: Self.libraryKey),
           let stored = try? JSONDecoder().decode(Library.self, from: data) {
            library = Self.sanitized(stored)
            if library != stored { persist() }
        } else {
            let legacy = defaults.stringArray(forKey: Self.legacyKey) ?? []
            let entries = legacy.compactMap { BentoColor(hex: $0) }
                .map { ColorEntry(color: $0) }
            library = Self.sanitized(Library(current: entries.first?.color, recents: entries))
            if !legacy.isEmpty { persist() }
        }
    }

    public func isPinned(_ color: BentoColor) -> Bool {
        pinned.contains { $0.color == color }
    }

    public func select(_ color: BentoColor) {
        library.current = color
        if !isPinned(color) {
            let entry = recents.first { $0.color == color } ?? ColorEntry(color: color)
            addRecent(entry)
        }
        persist()
    }

    @discardableResult
    public func pin(_ color: BentoColor) -> Bool {
        if isPinned(color) { return true }
        guard pinned.count < Self.maxPinned else { return false }

        let entry = recents.first { $0.color == color } ?? ColorEntry(color: color)
        library.recents.removeAll { $0.color == color }
        library.pinned.insert(entry, at: 0)
        persist()
        return true
    }

    public func unpin(_ color: BentoColor) {
        guard let index = pinned.firstIndex(where: { $0.color == color }) else { return }
        let entry = library.pinned.remove(at: index)
        addRecent(ColorEntry(id: entry.id, color: entry.color))
        persist()
    }

    public func rename(id: UUID, to name: String) {
        guard let index = pinned.firstIndex(where: { $0.id == id }) else { return }
        library.pinned[index] = ColorEntry(id: id, color: pinned[index].color, name: name)
        persist()
    }

    public func clearHistory() {
        library.recents.removeAll()
        persist()
    }

    /// Clears the current color, pins and recents and removes the persisted
    /// library. Used by Reset Bento to return to a fresh-install state.
    public func reset() {
        library = Library()
        defaults.removeObject(forKey: Self.libraryKey)
        defaults.removeObject(forKey: Self.legacyKey)
    }

    private func addRecent(_ entry: ColorEntry) {
        library.recents.removeAll { $0.color == entry.color }
        library.recents.insert(entry, at: 0)
        if recents.count > Self.maxRecents { library.recents.removeLast() }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(library) {
            defaults.set(data, forKey: Self.libraryKey)
        }
    }

    private static func sanitized(_ stored: Library) -> Library {
        var colors = Set<BentoColor>()
        var ids = Set<UUID>()

        func entries(_ source: [ColorEntry], limit: Int, keepNames: Bool) -> [ColorEntry] {
            var result: [ColorEntry] = []
            for entry in source {
                guard result.count < limit else { break }
                guard colors.insert(entry.color).inserted else { continue }
                var id = entry.id
                while !ids.insert(id).inserted { id = UUID() }
                let name = keepNames ? entry.name : nil
                result.append(ColorEntry(id: id, color: entry.color, name: name))
            }
            return result
        }

        let pinned = entries(stored.pinned, limit: maxPinned, keepNames: true)
        let recents = entries(stored.recents, limit: maxRecents, keepNames: false)
        return Library(current: stored.current, pinned: pinned, recents: recents)
    }
}
