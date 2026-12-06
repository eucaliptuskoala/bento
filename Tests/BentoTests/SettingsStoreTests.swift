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

        XCTAssertEqual(store.appearance, .system)
        XCTAssertEqual(store.focusPresets, [5, 10, 15])
        XCTAssertEqual(store.completionSound, "Glass")
        XCTAssertEqual(store.activePresetSlot, 0)
    }

    func testSettingsPersist() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.focusPresets = [4, 8, 12]
        store.completionSound = "Ping"
        store.appearance = .dark

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.focusPresets, [4, 8, 12])
        XCTAssertEqual(reloaded.completionSound, "Ping")
        XCTAssertEqual(reloaded.appearance, .dark)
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
        XCTAssertEqual(store.appearance, .system)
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

    func testAppearanceChangeCallback() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onAppearanceChange = { changes += 1 }

        store.appearance = .dark
        XCTAssertEqual(changes, 1)
    }

    func testAppearanceTitles() {
        XCTAssertEqual(AppearanceMode.native.title, "macOS")
        XCTAssertEqual(AppearanceMode.system.title, "System")
        XCTAssertEqual(AppearanceMode.light.title, "Light")
        XCTAssertEqual(AppearanceMode.dark.title, "Dark")
    }
}
