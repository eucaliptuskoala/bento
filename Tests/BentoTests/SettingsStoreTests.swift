import XCTest
@testable import BentoCore

@MainActor
final class SettingsStoreTests: XCTestCase {
    private func makeDefaults() -> (UserDefaults, String) {
        let name = "BentoTests.Settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return (defaults, name)
    }

    func testDefaults() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)

        XCTAssertEqual(store.appearance, .bento)
        XCTAssertEqual(store.theme, .system)
        XCTAssertEqual(store.themePreset, .paper)
        XCTAssertEqual(store.activeSettingsPage, .overview)
        XCTAssertEqual(store.focusPresets, [5, 10, 15])
        XCTAssertEqual(store.completionSound, "Glass")
        XCTAssertEqual(store.activePresetSlot, 0)
        XCTAssertFalse(store.showPanelOnLaunch)
        XCTAssertEqual(store.glassDarkening, SettingsStore.defaultGlassDarkening)
        XCTAssertEqual(store.breakMinutes, 5)
        XCTAssertEqual(store.longBreakMinutes, 15)
        XCTAssertEqual(store.longBreakEvery, 4)
        XCTAssertFalse(store.autoStartFocus)
    }

    func testSettingsPersist() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.focusPresets = [4, 8, 12]
        store.completionSound = "Ping"
        store.appearance = .native
        store.theme = .dark
        store.themePreset = .ember
        store.showPanelOnLaunch = true
        store.glassDarkening = 0.4

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.focusPresets, [4, 8, 12])
        XCTAssertEqual(reloaded.completionSound, "Ping")
        XCTAssertEqual(reloaded.appearance, .native)
        XCTAssertEqual(reloaded.theme, .dark)
        XCTAssertEqual(reloaded.themePreset, .ember)
        XCTAssertTrue(reloaded.showPanelOnLaunch)
        XCTAssertEqual(reloaded.glassDarkening, 0.4, accuracy: 0.0001)
    }

    func testSanitizeFillsAndClampsPresets() {
        XCTAssertEqual(SettingsStore.sanitize([]), [5, 10, 15])
        XCTAssertEqual(SettingsStore.sanitize([3]), [3, 10, 15])
        XCTAssertEqual(SettingsStore.sanitize([3, 4]), [3, 4, 15])
        XCTAssertEqual(SettingsStore.sanitize([0, -5, 121]), [1, 1, 120])
        XCTAssertEqual(SettingsStore.sanitize([3, 4, 5, 6]), [3, 4, 5])
    }

    func testClampedPreset() {
        XCTAssertEqual(SettingsStore.clampedPreset(0), 1)
        XCTAssertEqual(SettingsStore.clampedPreset(1), 1)
        XCTAssertEqual(SettingsStore.clampedPreset(60), 60)
        XCTAssertEqual(SettingsStore.clampedPreset(120), 120)
        XCTAssertEqual(SettingsStore.clampedPreset(121), 120)
    }

    func testInvalidStoredValuesFallBack() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("nonsense", forKey: "Bento.appearance")
        defaults.set(["not-an-int"], forKey: "Bento.focusPresets")
        defaults.set("Nope", forKey: "Bento.completionSound")

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.appearance, .bento)
        XCTAssertEqual(store.focusPresets, [5, 10, 15])
        XCTAssertEqual(store.completionSound, "Glass")
    }

    func testStoredPresetsAreSanitizedOnLoad() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set([0, 121, 30], forKey: "Bento.focusPresets")

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.focusPresets, [1, 120, 30])
    }

    func testActivePresetSlotIsTransient() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.activePresetSlot = 2

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.activePresetSlot, 0)
    }

    func testSettingsPageIsTransient() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.activeSettingsPage, .overview)

        store.activeSettingsPage = .focusBreaks

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.activeSettingsPage, .overview)
    }

    func testSettingsPageTitles() {
        XCTAssertEqual(
            SettingsPage.allCases,
            [.overview, .appearance, .focusBreaks, .modules, .shortcuts, .system, .aboutReset]
        )
        XCTAssertNil(SettingsPage.overview.title)
        XCTAssertEqual(SettingsPage.appearance.title, "Appearance")
        XCTAssertEqual(SettingsPage.focusBreaks.title, "Focus & Breaks")
        XCTAssertEqual(SettingsPage.modules.title, "Modules")
        XCTAssertEqual(SettingsPage.shortcuts.title, "Shortcuts")
        XCTAssertEqual(SettingsPage.system.title, "System")
        XCTAssertEqual(SettingsPage.aboutReset.title, "About & Reset")
    }

    func testVisualChangeCallback() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onVisualChange = { changes += 1 }

        store.appearance = .native
        store.theme = .dark
        store.themePreset = .nord
        XCTAssertEqual(changes, 3)
    }

    func testThemePresetDefaultsToPaperAndPersists() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.themePreset, .paper)

        store.themePreset = .nord
        XCTAssertEqual(SettingsStore(defaults: defaults).themePreset, .nord)
    }

    func testRemovedGruvboxFallsBackToPaper() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("gruvbox", forKey: "Bento.themePreset")

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.themePreset, .paper)
        XCTAssertEqual(defaults.string(forKey: "Bento.themePreset"), "paper")
    }

    func testInvalidThemePresetFallsBackToPaper() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("sepia", forKey: "Bento.themePreset")

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.themePreset, .paper)
        XCTAssertEqual(defaults.string(forKey: "Bento.themePreset"), "paper")
    }

    func testThemeDefaultsToSystemAndPersists() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.theme, .system)

        store.theme = .light
        XCTAssertEqual(SettingsStore(defaults: defaults).theme, .light)

        store.theme = .dark
        XCTAssertEqual(SettingsStore(defaults: defaults).theme, .dark)
    }

    func testInvalidThemeFallsBackToSystem() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("sepia", forKey: "Bento.theme")

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.theme, .system)
        XCTAssertEqual(defaults.string(forKey: "Bento.theme"), "system")
    }

    func testThemeTitles() {
        XCTAssertEqual(ThemeMode.allCases, [.system, .light, .dark])
        XCTAssertEqual(ThemeMode.system.title, "system")
        XCTAssertEqual(ThemeMode.light.title, "light")
        XCTAssertEqual(ThemeMode.dark.title, "dark")
    }

    func testAppearanceTitles() {
        XCTAssertEqual(AppearanceMode.native.title, "macOS")
        XCTAssertEqual(AppearanceMode.bento.title, "Bento")
        XCTAssertEqual(AppearanceMode.allCases, [.native, .bento])
    }

    func testLegacyNativeAppearanceIsKept() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("native", forKey: "Bento.appearance")

        XCTAssertEqual(SettingsStore(defaults: defaults).appearance, .native)
    }

    func testLegacyAppearanceModesMigrateToBento() {
        for legacy in ["system", "light", "dark"] {
            let (defaults, name) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: name) }

            defaults.set(legacy, forKey: "Bento.appearance")

            let store = SettingsStore(defaults: defaults)
            XCTAssertEqual(store.appearance, .bento, "legacy value \(legacy)")
            XCTAssertEqual(
                defaults.string(forKey: "Bento.appearance"),
                "bento",
                "legacy value \(legacy) should be rewritten"
            )
        }
    }

    func testGlassDarkeningIsClampedAndPersisted() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.glassDarkening = -1
        XCTAssertEqual(store.glassDarkening, 0)

        store.glassDarkening = 2
        XCTAssertEqual(store.glassDarkening, 1)

        store.glassDarkening = 0.35
        XCTAssertEqual(
            SettingsStore(defaults: defaults).glassDarkening,
            0.35,
            accuracy: 0.0001
        )
    }

    func testStoredGlassDarkeningIsClamped() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set(4.5, forKey: "Bento.glassDarkening")

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.glassDarkening, 1)
        XCTAssertEqual(defaults.double(forKey: "Bento.glassDarkening"), 1, accuracy: 0.0001)
    }

    func testLegacyGlassOpacityMigratesToDarkening() {
        let (positiveDefaults, positiveName) = makeDefaults()
        defer { positiveDefaults.removePersistentDomain(forName: positiveName) }
        positiveDefaults.set(0.4, forKey: "Bento.glassOpacity")

        XCTAssertEqual(
            SettingsStore(defaults: positiveDefaults).glassDarkening,
            0.4,
            accuracy: 0.0001
        )

        let (zeroDefaults, zeroName) = makeDefaults()
        defer { zeroDefaults.removePersistentDomain(forName: zeroName) }
        zeroDefaults.set(0, forKey: "Bento.glassOpacity")

        XCTAssertEqual(
            SettingsStore(defaults: zeroDefaults).glassDarkening,
            SettingsStore.defaultGlassDarkening,
            accuracy: 0.0001
        )
    }

    func testBreakSettingsPersist() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.breakMinutes = 8
        store.longBreakMinutes = 25
        store.longBreakEvery = 3
        store.autoStartFocus = true

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.breakMinutes, 8)
        XCTAssertEqual(reloaded.longBreakMinutes, 25)
        XCTAssertEqual(reloaded.longBreakEvery, 3)
        XCTAssertTrue(reloaded.autoStartFocus)
    }

    func testBreakSettingsClamp() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.breakMinutes = 0
        XCTAssertEqual(store.breakMinutes, 1)

        store.breakMinutes = 99
        XCTAssertEqual(store.breakMinutes, 60)

        store.longBreakMinutes = 1
        XCTAssertEqual(store.longBreakMinutes, 60)

        store.longBreakMinutes = 500
        XCTAssertEqual(store.longBreakMinutes, 120)

        store.longBreakEvery = 1
        XCTAssertEqual(store.longBreakEvery, 2)

        store.longBreakEvery = 99
        XCTAssertEqual(store.longBreakEvery, 8)
    }

    func testShortBreakRaisesTheLongBreakFloor() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.breakMinutes = 12
        XCTAssertEqual(store.longBreakMinutes, 15)

        store.breakMinutes = 20
        XCTAssertEqual(store.longBreakMinutes, 20)
    }

    func testStoredBreakSettingsAreClampedOnLoad() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set(0, forKey: "Bento.breakMinutes")
        defaults.set(0, forKey: "Bento.longBreakMinutes")
        defaults.set(1, forKey: "Bento.longBreakEvery")

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.breakMinutes, 1)
        XCTAssertEqual(store.longBreakMinutes, 1)
        XCTAssertEqual(store.longBreakEvery, 2)
    }

    func testFocusSettingsCallbackFiresForEveryBreakSetting() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onFocusSettingsChange = { changes += 1 }

        store.breakMinutes = 7
        store.longBreakMinutes = 20
        store.longBreakEvery = 3
        store.autoStartFocus = true

        XCTAssertGreaterThanOrEqual(changes, 4)
    }
}
