import Combine
import Foundation

public enum AppearanceMode: String, CaseIterable, Identifiable {
    case native
    case bento

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .native: return "macOS"
        case .bento: return "Bento"
        }
    }
}

public enum ThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var title: String { rawValue }
}

public enum SettingsTab: String, CaseIterable, Identifiable {
    case system
    case appearance
    case focusTimer

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .system: return "system"
        case .appearance: return "appearance"
        case .focusTimer: return "focus timer"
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
    public static let defaultGlassDarkening: Double = 0
    public static let defaultBreakMinutes = 5
    public static let defaultLongBreakMinutes = 15
    public static let defaultLongBreakEvery = 4
    public static let minBreakMinutes = 1
    public static let maxBreakMinutes = 60
    public static let minLongBreakMinutes = 1
    public static let maxLongBreakMinutes = 120
    public static let minLongBreakEvery = 2
    public static let maxLongBreakEvery = 8

    @Published public var appearance: AppearanceMode {
        didSet {
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
            onVisualChange?()
        }
    }

    /// Light/dark override for the Bento theme. The native surface always
    /// follows macOS, like the menu bar.
    @Published public var theme: ThemeMode {
        didSet {
            defaults.set(theme.rawValue, forKey: Keys.theme)
            onVisualChange?()
        }
    }

    public var onVisualChange: (@MainActor () -> Void)?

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

    @Published public var showPanelOnLaunch: Bool {
        didSet {
            defaults.set(showPanelOnLaunch, forKey: Keys.showPanelOnLaunch)
        }
    }

    @Published public var breakMinutes: Int {
        didSet {
            let clamped = Self.clampedBreakMinutes(breakMinutes)
            guard clamped == breakMinutes else {
                breakMinutes = clamped
                return
            }
            if longBreakMinutes < breakMinutes {
                longBreakMinutes = breakMinutes
            }
            defaults.set(breakMinutes, forKey: Keys.breakMinutes)
            onFocusSettingsChange?()
        }
    }

    @Published public var longBreakMinutes: Int {
        didSet {
            let clamped = Self.clampedLongBreakMinutes(
                longBreakMinutes,
                shortBreak: breakMinutes
            )
            guard clamped == longBreakMinutes else {
                longBreakMinutes = clamped
                return
            }
            defaults.set(longBreakMinutes, forKey: Keys.longBreakMinutes)
            onFocusSettingsChange?()
        }
    }

    @Published public var longBreakEvery: Int {
        didSet {
            let clamped = Self.clampedLongBreakEvery(longBreakEvery)
            guard clamped == longBreakEvery else {
                longBreakEvery = clamped
                return
            }
            defaults.set(longBreakEvery, forKey: Keys.longBreakEvery)
            onFocusSettingsChange?()
        }
    }

    @Published public var autoStartFocus: Bool {
        didSet {
            defaults.set(autoStartFocus, forKey: Keys.autoStartFocus)
            onFocusSettingsChange?()
        }
    }

    /// Called whenever a setting that affects the pomodoro engine changes.
    public var onFocusSettingsChange: (@MainActor () -> Void)?

    @Published private var glassDarkeningStorage: Double

    /// Strength of the neutral dimming layer drawn over the system glass in
    /// the macOS appearance. 0 leaves the system material untouched; 1 is the
    /// maximum darkening.
    public var glassDarkening: Double {
        get { glassDarkeningStorage }
        set {
            let clamped = Self.clampedGlassDarkening(newValue)
            guard clamped != glassDarkeningStorage else { return }
            glassDarkeningStorage = clamped
            defaults.set(clamped, forKey: Keys.glassDarkening)
        }
    }

    /// Selected preset slot in the settings pane. Transient, never persisted.
    @Published public var activePresetSlot = 0

    /// Selected settings tab. Transient so it survives the appearance-driven
    /// view rebuild without leaking into the next launch.
    @Published public var activeSettingsTab: SettingsTab = .system

    private enum Keys {
        static let appearance = "Bento.appearance"
        static let theme = "Bento.theme"
        static let focusPresets = "Bento.focusPresets"
        static let completionSound = "Bento.completionSound"
        static let showPanelOnLaunch = "Bento.showPanelOnLaunch"
        static let glassDarkening = "Bento.glassDarkening"
        static let legacyGlassOpacity = "Bento.glassOpacity"
        static let breakMinutes = "Bento.breakMinutes"
        static let longBreakMinutes = "Bento.longBreakMinutes"
        static let longBreakEvery = "Bento.longBreakEvery"
        static let autoStartFocus = "Bento.autoStartFocus"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let storedAppearance = defaults.string(forKey: Keys.appearance)
        let appearance: AppearanceMode
        switch storedAppearance {
        case AppearanceMode.native.rawValue:
            appearance = .native
        case AppearanceMode.bento.rawValue, "system", "light", "dark":
            appearance = .bento
        default:
            appearance = .bento
        }
        self.appearance = appearance
        if storedAppearance != appearance.rawValue {
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
        }

        let storedTheme = defaults.string(forKey: Keys.theme)
        let theme = ThemeMode(rawValue: storedTheme ?? "") ?? .system
        self.theme = theme
        if storedTheme != theme.rawValue {
            defaults.set(theme.rawValue, forKey: Keys.theme)
        }

        let storedPresets = defaults.array(forKey: Keys.focusPresets) as? [Int]
            ?? Self.defaultPresets
        self.focusPresets = Self.sanitize(storedPresets)

        let storedSound = defaults.string(forKey: Keys.completionSound)
            ?? Self.defaultSoundName
        self.completionSound = Self.soundNames.contains(storedSound)
            ? storedSound
            : Self.defaultSoundName

        self.showPanelOnLaunch = defaults.object(forKey: Keys.showPanelOnLaunch) as? Bool
            ?? false

        let storedBreakMinutes = defaults.object(forKey: Keys.breakMinutes) as? Int
            ?? Self.defaultBreakMinutes
        let breakMinutes = Self.clampedBreakMinutes(storedBreakMinutes)
        self.breakMinutes = breakMinutes
        if storedBreakMinutes != breakMinutes {
            defaults.set(breakMinutes, forKey: Keys.breakMinutes)
        }

        let storedLongBreakMinutes = defaults.object(forKey: Keys.longBreakMinutes) as? Int
            ?? Self.defaultLongBreakMinutes
        let longBreakMinutes = Self.clampedLongBreakMinutes(
            storedLongBreakMinutes,
            shortBreak: breakMinutes
        )
        self.longBreakMinutes = longBreakMinutes
        if storedLongBreakMinutes != longBreakMinutes {
            defaults.set(longBreakMinutes, forKey: Keys.longBreakMinutes)
        }

        let storedLongBreakEvery = defaults.object(forKey: Keys.longBreakEvery) as? Int
            ?? Self.defaultLongBreakEvery
        let longBreakEvery = Self.clampedLongBreakEvery(storedLongBreakEvery)
        self.longBreakEvery = longBreakEvery
        if storedLongBreakEvery != longBreakEvery {
            defaults.set(longBreakEvery, forKey: Keys.longBreakEvery)
        }

        self.autoStartFocus = defaults.object(forKey: Keys.autoStartFocus) as? Bool
            ?? false

        let storedGlassDarkening = (defaults.object(forKey: Keys.glassDarkening) as? NSNumber)?
            .doubleValue
        let legacyGlassOpacity = (defaults.object(forKey: Keys.legacyGlassOpacity) as? NSNumber)?
            .doubleValue
        // The old opacity carried the same 0...1 scale; on the new darkening
        // control zero still means untouched glass and higher values dim it.
        let glassDarkening = Self.clampedGlassDarkening(
            storedGlassDarkening
                ?? legacyGlassOpacity
                ?? Self.defaultGlassDarkening
        )
        self.glassDarkeningStorage = glassDarkening
        if storedGlassDarkening != glassDarkening {
            defaults.set(glassDarkening, forKey: Keys.glassDarkening)
        }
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

    public static func clampedBreakMinutes(_ minutes: Int) -> Int {
        min(max(minutes, minBreakMinutes), maxBreakMinutes)
    }

    public static func clampedLongBreakMinutes(_ minutes: Int, shortBreak: Int) -> Int {
        let floor = clampedBreakMinutes(shortBreak)
        return min(max(minutes, floor), maxLongBreakMinutes)
    }

    public static func clampedLongBreakEvery(_ cycles: Int) -> Int {
        min(max(cycles, minLongBreakEvery), maxLongBreakEvery)
    }

    public static func clampedGlassDarkening(_ value: Double) -> Double {
        guard value.isFinite else { return defaultGlassDarkening }
        return min(max(value, 0), 1)
    }
}
