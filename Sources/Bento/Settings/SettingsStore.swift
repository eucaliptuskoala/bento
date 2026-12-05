import AppKit
import Combine
import Foundation

enum AppearanceMode: String, CaseIterable, Identifiable {
    case native
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .native: return "macOS"
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

@MainActor
final class SettingsStore: ObservableObject {
    static let defaultPresets = [5, 10, 15]
    static let minPresetMinutes = 1
    static let maxPresetMinutes = 120
    static let defaultSoundName = "Glass"
    static let soundNames = [
        "Glass", "Ping", "Pop", "Tink", "Purr", "Submarine",
        "Basso", "Blow", "Bottle", "Frog", "Funk", "Hero", "Morse", "Sosumi"
    ]

    static var availableSoundNames: [String] {
        soundNames.filter { NSSound(named: NSSound.Name($0)) != nil }
    }

    @Published var appearance: AppearanceMode {
        didSet {
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
            applyAppearance()
            onAppearanceChange?()
        }
    }

    var onAppearanceChange: (@MainActor () -> Void)?

    @Published var focusPresets: [Int] {
        didSet {
            defaults.set(focusPresets, forKey: Keys.focusPresets)
        }
    }

    @Published var completionSound: String {
        didSet {
            defaults.set(completionSound, forKey: Keys.completionSound)
        }
    }

    /// Selected preset slot in the settings pane. Transient, never persisted.
    @Published var activePresetSlot = 0

    private enum Keys {
        static let appearance = "Bento.appearance"
        static let focusPresets = "Bento.focusPresets"
        static let completionSound = "Bento.completionSound"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let storedAppearance = defaults.string(forKey: Keys.appearance)
            ?? AppearanceMode.system.rawValue
        self.appearance = AppearanceMode(rawValue: storedAppearance) ?? .system

        let storedPresets = defaults.array(forKey: Keys.focusPresets) as? [Int]
            ?? Self.defaultPresets
        self.focusPresets = Self.sanitize(storedPresets)

        let storedSound = defaults.string(forKey: Keys.completionSound)
            ?? Self.defaultSoundName
        self.completionSound = Self.availableSoundNames.contains(storedSound)
            ? storedSound
            : Self.defaultSoundName
    }

    func applyAppearance() {
        Theme.style = appearance == .native ? .native : .bento

        switch appearance {
        case .native, .system:
            NSApplication.shared.appearance = nil
        case .light:
            NSApplication.shared.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        }
    }

    static func sanitize(_ presets: [Int]) -> [Int] {
        var result = Array(presets.prefix(3))
        while result.count < 3 {
            result.append(defaultPresets[result.count])
        }
        return result.map { clampedPreset($0) }
    }

    static func clampedPreset(_ minutes: Int) -> Int {
        min(max(minutes, minPresetMinutes), maxPresetMinutes)
    }
}
