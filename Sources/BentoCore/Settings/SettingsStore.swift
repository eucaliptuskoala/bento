import Combine
import Foundation

public enum AppearanceMode: String, CaseIterable, Identifiable {
    case native
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .native: return "macOS"
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

@MainActor
public final class SettingsStore: ObservableObject {
    public static let defaultPresets = [5, 10, 15]
    public static let minPresetMinutes = 1
    public static let maxPresetMinutes = 120
    public static let defaultSoundName = "Glass"
    public static let soundNames = [
        "Glass", "Ping", "Pop", "Tink", "Purr", "Submarine",
        "Basso", "Blow", "Bottle", "Frog", "Funk", "Hero", "Morse", "Sosumi"
    ]

    @Published public var appearance: AppearanceMode {
        didSet {
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
            onAppearanceChange?()
        }
    }

    public var onAppearanceChange: (@MainActor () -> Void)?

    @Published public var focusPresets: [Int] {
        didSet {
            defaults.set(focusPresets, forKey: Keys.focusPresets)
        }
    }

    @Published public var completionSound: String {
        didSet {
            defaults.set(completionSound, forKey: Keys.completionSound)
        }
    }

    /// Selected preset slot in the settings pane. Transient, never persisted.
    @Published public var activePresetSlot = 0

    private enum Keys {
        static let appearance = "Bento.appearance"
        static let focusPresets = "Bento.focusPresets"
        static let completionSound = "Bento.completionSound"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let storedAppearance = defaults.string(forKey: Keys.appearance)
            ?? AppearanceMode.system.rawValue
        self.appearance = AppearanceMode(rawValue: storedAppearance) ?? .system

        let storedPresets = defaults.array(forKey: Keys.focusPresets) as? [Int]
            ?? Self.defaultPresets
        self.focusPresets = Self.sanitize(storedPresets)

        let storedSound = defaults.string(forKey: Keys.completionSound)
            ?? Self.defaultSoundName
        self.completionSound = Self.soundNames.contains(storedSound)
            ? storedSound
            : Self.defaultSoundName
    }

    public static func sanitize(_ presets: [Int]) -> [Int] {
        var result = Array(presets.prefix(3))
        while result.count < 3 {
            result.append(defaultPresets[result.count])
        }
        return result.map { clampedPreset($0) }
    }

    public static func clampedPreset(_ minutes: Int) -> Int {
        min(max(minutes, minPresetMinutes), maxPresetMinutes)
    }
}
