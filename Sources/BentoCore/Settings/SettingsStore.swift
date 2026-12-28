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

public enum SettingsPage: String, CaseIterable, Identifiable {
    case overview
    case appearance
    case focusBreaks
    case modules
    case shortcuts
    case system
    case aboutReset

    public var id: String { rawValue }

    /// Drill-in page title. The overview uses the settings header instead.
    public var title: String? {
        switch self {
        case .overview: return nil
        case .appearance: return "Appearance"
        case .focusBreaks: return "Focus & Breaks"
        case .modules: return "Modules"
        case .shortcuts: return "Shortcuts"
        case .system: return "System"
        case .aboutReset: return "About & Reset"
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
            guard !isResetting else { return }
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
            onVisualChange?()
        }
    }

    /// Light/dark override for the Bento theme. The native surface always
    /// follows macOS, like the menu bar.
    @Published public var theme: ThemeMode {
        didSet {
            guard !isResetting else { return }
            defaults.set(theme.rawValue, forKey: Keys.theme)
            onVisualChange?()
        }
    }

    /// Curated palette applied to the Bento surface style.
    @Published public var themePreset: ThemePreset {
        didSet {
            guard !isResetting else { return }
            defaults.set(themePreset.rawValue, forKey: Keys.themePreset)
            onVisualChange?()
        }
    }

    public var onVisualChange: (@MainActor () -> Void)?

    @Published public var focusPresets: [Int] {
        didSet {
            guard !isResetting else { return }
            defaults.set(focusPresets, forKey: Keys.focusPresets)
        }
    }

    @Published public var completionSound: String {
        didSet {
            guard !isResetting else { return }
            defaults.set(completionSound, forKey: Keys.completionSound)
        }
    }

    @Published public var showPanelOnLaunch: Bool {
        didSet {
            guard !isResetting else { return }
            defaults.set(showPanelOnLaunch, forKey: Keys.showPanelOnLaunch)
        }
    }

    @Published public var breakMinutes: Int {
        didSet {
            guard !isResetting else { return }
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
            guard !isResetting else { return }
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
            guard !isResetting else { return }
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
            guard !isResetting else { return }
            defaults.set(autoStartFocus, forKey: Keys.autoStartFocus)
            onFocusSettingsChange?()
        }
    }

    /// Called whenever a setting that affects the pomodoro engine changes.
    public var onFocusSettingsChange: (@MainActor () -> Void)?

    /// Called when one or more optional modules are enabled or disabled.
    public var onFeaturesChange: (@MainActor () -> Void)?

    /// Called when a shortcut is changed, cleared or reset.
    public var onHotKeysChange: (@MainActor () -> Void)?

    @Published private var enabledFeaturesStorage: Set<AppFeature>

    @Published private var hotKeyStorage: [HotKeyAction: HotKeyShortcut]

    /// Shortcuts that macOS refused to register because another app owns them.
    /// Transient; updated by the app delegate after each registration attempt.
    @Published public private(set) var hotKeyRegistrationFailures: Set<HotKeyAction> = []

    /// Called when shortcut recording starts or ends so the app can temporarily
    /// unregister global bindings and let the recorder see the key press.
    public var onRecordingStateChange: (@MainActor () -> Void)?

    /// True while the settings UI is capturing a shortcut. Global handlers
    /// ignore key presses during recording so the current binding does not run.
    public var isRecordingHotKey = false {
        didSet {
            guard isRecordingHotKey != oldValue else { return }
            onRecordingStateChange?()
        }
    }

    /// False until setup has been completed or dismissed for the first time.
    @Published public private(set) var hasCompletedSetup: Bool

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

    /// Selected settings page. Transient so it survives the appearance-driven
    /// view rebuild without leaking into the next launch.
    @Published public var activeSettingsPage: SettingsPage = .overview

    private enum Keys {
        static let appearance = "Bento.appearance"
        static let theme = "Bento.theme"
        static let themePreset = "Bento.themePreset"
        static let focusPresets = "Bento.focusPresets"
        static let completionSound = "Bento.completionSound"
        static let showPanelOnLaunch = "Bento.showPanelOnLaunch"
        static let glassDarkening = "Bento.glassDarkening"
        static let legacyGlassOpacity = "Bento.glassOpacity"
        static let breakMinutes = "Bento.breakMinutes"
        static let longBreakMinutes = "Bento.longBreakMinutes"
        static let longBreakEvery = "Bento.longBreakEvery"
        static let autoStartFocus = "Bento.autoStartFocus"
        static let enabledFeatures = "Bento.enabledFeatures"
        static let hotKeys = "Bento.hotKeys"
        static let hotKeysConfigured = "Bento.hotKeysConfigured"
        static let hasCompletedSetup = "Bento.hasCompletedSetup"

        static let all = [
            appearance, theme, themePreset, focusPresets, completionSound,
            showPanelOnLaunch, glassDarkening, legacyGlassOpacity, breakMinutes,
            longBreakMinutes, longBreakEvery, autoStartFocus, enabledFeatures,
            hotKeys, hotKeysConfigured, hasCompletedSetup
        ]

        /// Preferences written by releases before first-run setup existed.
        static let legacySetupMarkers = [
            appearance, theme, focusPresets, completionSound, showPanelOnLaunch,
            glassDarkening, legacyGlassOpacity, breakMinutes, longBreakMinutes,
            longBreakEvery, autoStartFocus, LanguagePreference.defaultsKey
        ]
    }

    public let defaults: UserDefaults
    private var isResetting = false

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        // Determine first-run state before this initializer writes defaults of
        // its own. Existing installations are upgraded as already set up.
        let storedCompleted = defaults.object(forKey: Keys.hasCompletedSetup) as? Bool
        let hasLegacyPreferences = Keys.legacySetupMarkers.contains {
            defaults.object(forKey: $0) != nil
        }
        let completedSetup = storedCompleted ?? hasLegacyPreferences
        self.hasCompletedSetup = completedSetup
        if storedCompleted == nil {
            defaults.set(completedSetup, forKey: Keys.hasCompletedSetup)
        }

        let storedFeatures = defaults.stringArray(forKey: Keys.enabledFeatures)
        let parsedFeatures = Set(
            (storedFeatures ?? []).compactMap(AppFeature.init(rawValue:))
        )
        let enabledFeatures = parsedFeatures.isEmpty
            ? Set(AppFeature.allCases)
            : parsedFeatures
        self.enabledFeaturesStorage = enabledFeatures
        if let storedFeatures,
           Set(storedFeatures) != Set(enabledFeatures.map(\.rawValue)) {
            defaults.set(
                AppFeature.allCases.filter(enabledFeatures.contains).map(\.rawValue),
                forKey: Keys.enabledFeatures
            )
        }

        let hotKeysConfigured = defaults.bool(forKey: Keys.hotKeysConfigured)
        let storedHotKeys = defaults.dictionary(forKey: Keys.hotKeys)
        let decodedHotKeys = Self.decodeHotKeys(storedHotKeys)
        let hotKeys = Self.sanitizedHotKeys(decodedHotKeys)
        self.hotKeyStorage = hotKeysConfigured ? hotKeys : Self.defaultHotKeys
        if let storedHotKeys, hotKeysConfigured {
            let normalized = Self.encodeHotKeys(hotKeys)
            if (storedHotKeys as NSDictionary) != (normalized as NSDictionary) {
                defaults.set(normalized, forKey: Keys.hotKeys)
            }
        }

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

        let storedPreset = defaults.string(forKey: Keys.themePreset)
        let themePreset = storedPreset.flatMap(ThemePreset.init(rawValue:)) ?? .paper
        self.themePreset = themePreset
        if storedPreset != themePreset.rawValue {
            defaults.set(themePreset.rawValue, forKey: Keys.themePreset)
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

    // MARK: - Features

    public var enabledFeatures: Set<AppFeature> {
        enabledFeaturesStorage
    }

    public func isFeatureEnabled(_ feature: AppFeature) -> Bool {
        enabledFeaturesStorage.contains(feature)
    }

    /// Enables or disables a module. Returns false when the last enabled
    /// module would be turned off; at least one module stays available.
    @discardableResult
    public func setFeature(_ feature: AppFeature, enabled: Bool) -> Bool {
        var updated = enabledFeaturesStorage
        let isEnabled = updated.contains(feature)
        guard isEnabled != enabled else { return true }
        if enabled {
            updated.insert(feature)
        } else {
            guard updated.count > 1 else { return false }
            updated.remove(feature)
        }
        enabledFeaturesStorage = updated
        defaults.set(
            AppFeature.allCases.filter(updated.contains).map(\.rawValue),
            forKey: Keys.enabledFeatures
        )
        onFeaturesChange?()
        return true
    }

    // MARK: - Setup

    public func completeSetup() {
        guard !hasCompletedSetup else { return }
        hasCompletedSetup = true
        defaults.set(true, forKey: Keys.hasCompletedSetup)
    }

    // MARK: - Hotkeys

    public static let defaultHotKeys = HotKeyAction.defaultShortcuts

    public var hotKeyBindings: [HotKeyAction: HotKeyShortcut] {
        hotKeyStorage
    }

    public func hotKey(for action: HotKeyAction) -> HotKeyShortcut? {
        hotKeyStorage[action]
    }

    @discardableResult
    public func setHotKey(
        _ shortcut: HotKeyShortcut?,
        for action: HotKeyAction
    ) -> HotKeyValidationError? {
        if let shortcut,
           let error = HotKeyValidator.validate(
               shortcut,
               for: action,
               against: hotKeyStorage
           ) {
            return error
        }
        var updated = hotKeyStorage
        if let shortcut {
            updated[action] = shortcut
        } else {
            updated.removeValue(forKey: action)
        }
        hotKeyStorage = updated
        if !hotKeyRegistrationFailures.isEmpty {
            hotKeyRegistrationFailures.remove(action)
        }
        persistHotKeys()
        onHotKeysChange?()
        return nil
    }

    public func replaceHotKeyBindings(_ bindings: [HotKeyAction: HotKeyShortcut]) {
        hotKeyStorage = Self.sanitizedHotKeys(bindings)
        hotKeyRegistrationFailures = []
        persistHotKeys()
        onHotKeysChange?()
    }

    public func resetHotKeys() {
        hotKeyStorage = Self.defaultHotKeys
        hotKeyRegistrationFailures = []
        persistHotKeys()
        onHotKeysChange?()
    }

    /// Stores the outcome of the latest Carbon registration pass.
    public func setHotKeyRegistrationFailures(_ failures: Set<HotKeyAction>) {
        guard failures != hotKeyRegistrationFailures else { return }
        hotKeyRegistrationFailures = failures
    }

    private func persistHotKeys() {
        defaults.set(Self.encodeHotKeys(hotKeyStorage), forKey: Keys.hotKeys)
        defaults.set(true, forKey: Keys.hotKeysConfigured)
    }

    private static func sanitizedHotKeys(
        _ bindings: [HotKeyAction: HotKeyShortcut]
    ) -> [HotKeyAction: HotKeyShortcut] {
        var result: [HotKeyAction: HotKeyShortcut] = [:]
        for action in HotKeyAction.allCases {
            guard let shortcut = bindings[action],
                  shortcut.modifiers.hasGlobalModifier else { continue }
            if result.values.contains(shortcut) { continue }
            result[action] = shortcut
        }
        return result
    }

    private static func encodeHotKeys(
        _ bindings: [HotKeyAction: HotKeyShortcut]
    ) -> [String: [String: Int]] {
        var result: [String: [String: Int]] = [:]
        for (action, shortcut) in bindings {
            result[action.rawValue] = [
                "keyCode": Int(shortcut.keyCode),
                "modifiers": Int(shortcut.modifiers.rawValue)
            ]
        }
        return result
    }

    private static func decodeHotKeys(
        _ stored: [String: Any]?
    ) -> [HotKeyAction: HotKeyShortcut] {
        guard let stored else { return [:] }
        var result: [HotKeyAction: HotKeyShortcut] = [:]
        for action in HotKeyAction.allCases {
            guard let raw = stored[action.rawValue] as? [String: Any],
                  let keyCode = (raw["keyCode"] as? NSNumber)?.uint32Value,
                  let rawModifiers = (raw["modifiers"] as? NSNumber)?.uint32Value
            else { continue }
            let modifiers = HotKeyModifiers(
                rawValue: rawModifiers & HotKeyModifiers.supported.rawValue
            )
            guard modifiers.hasGlobalModifier else { continue }
            result[action] = HotKeyShortcut(
                keyCode: keyCode,
                modifiers: modifiers
            )
        }
        return result
    }

    // MARK: - Reset

    /// Restores every preference to a clean first-run state and removes the
    /// persisted keys so the next launch behaves like a fresh install.
    public func resetAll() {
        isResetting = true
        appearance = .bento
        theme = .system
        themePreset = .paper
        focusPresets = Self.defaultPresets
        completionSound = Self.defaultSoundName
        showPanelOnLaunch = false
        breakMinutes = Self.defaultBreakMinutes
        longBreakMinutes = Self.defaultLongBreakMinutes
        longBreakEvery = Self.defaultLongBreakEvery
        autoStartFocus = false
        glassDarkeningStorage = Self.defaultGlassDarkening
        enabledFeaturesStorage = Set(AppFeature.allCases)
        hotKeyStorage = Self.defaultHotKeys
        hotKeyRegistrationFailures = []
        hasCompletedSetup = false
        activePresetSlot = 0
        activeSettingsPage = .overview
        isResetting = false
        isRecordingHotKey = false

        for key in Keys.all {
            defaults.removeObject(forKey: key)
        }
        LanguagePreference.reset(in: defaults)
        // Keep an explicit false marker so a subsequent launch treats this as
        // a fresh install rather than an upgraded pre-setup installation.
        defaults.set(false, forKey: Keys.hasCompletedSetup)

        onVisualChange?()
        onFocusSettingsChange?()
        onFeaturesChange?()
        onHotKeysChange?()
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
