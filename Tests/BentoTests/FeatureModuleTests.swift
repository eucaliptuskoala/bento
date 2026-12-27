import XCTest
@testable import BentoCore

private final class FeatureSleepAssertion: SleepAsserting {
    private(set) var active = false

    var isActive: Bool { active }

    @discardableResult
    func acquire(reason: String) -> Bool {
        active = true
        return true
    }

    func release() {
        active = false
    }
}

@MainActor
final class FeatureModuleTests: XCTestCase {
    private func makeDefaults() -> (UserDefaults, String) {
        let name = "BentoTests.Features.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return (defaults, name)
    }

    func testFreshInstallStartsWithAllModulesAndIncompleteSetup() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)

        XCTAssertEqual(store.enabledFeatures, Set(AppFeature.allCases))
        XCTAssertFalse(store.hasCompletedSetup)
        XCTAssertEqual(defaults.object(forKey: "Bento.hasCompletedSetup") as? Bool, false)
    }

    func testLegacyPreferencesCountAsCompletedSetup() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("dark", forKey: "Bento.theme")

        let store = SettingsStore(defaults: defaults)

        XCTAssertTrue(store.hasCompletedSetup)
        XCTAssertEqual(defaults.object(forKey: "Bento.hasCompletedSetup") as? Bool, true)
    }

    func testLegacyLanguagePreferenceCountsAsCompletedSetup() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("ru", forKey: LanguagePreference.defaultsKey)

        XCTAssertTrue(SettingsStore(defaults: defaults).hasCompletedSetup)
    }

    func testStoredSetupFlagWinsOverLegacyPreferences() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("dark", forKey: "Bento.theme")
        defaults.set(false, forKey: "Bento.hasCompletedSetup")

        XCTAssertFalse(SettingsStore(defaults: defaults).hasCompletedSetup)
    }

    func testCompleteSetupPersists() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.completeSetup()

        XCTAssertTrue(store.hasCompletedSetup)
        XCTAssertTrue(SettingsStore(defaults: defaults).hasCompletedSetup)
    }

    func testFeaturesDefaultToEnabledAndPersistChanges() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onFeaturesChange = { changes += 1 }

        XCTAssertTrue(store.setFeature(.awake, enabled: false))
        XCTAssertEqual(changes, 1)
        XCTAssertFalse(store.isFeatureEnabled(.awake))
        XCTAssertTrue(store.isFeatureEnabled(.focus))
        XCTAssertTrue(store.isFeatureEnabled(.devices))
        XCTAssertTrue(store.isFeatureEnabled(.color))

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.enabledFeatures, [.focus, .devices, .color])

        XCTAssertTrue(store.setFeature(.awake, enabled: true))
        XCTAssertEqual(changes, 2)
        XCTAssertEqual(
            SettingsStore(defaults: defaults).enabledFeatures,
            Set(AppFeature.allCases)
        )
    }

    func testLastEnabledModuleCannotBeDisabled() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onFeaturesChange = { changes += 1 }

        XCTAssertTrue(store.setFeature(.focus, enabled: false))
        XCTAssertTrue(store.setFeature(.awake, enabled: false))
        XCTAssertTrue(store.setFeature(.devices, enabled: false))
        XCTAssertEqual(changes, 3)
        XCTAssertEqual(store.enabledFeatures, [.color])

        XCTAssertFalse(store.setFeature(.color, enabled: false))
        XCTAssertEqual(changes, 3)
        XCTAssertEqual(store.enabledFeatures, [.color])
        XCTAssertEqual(
            SettingsStore(defaults: defaults).enabledFeatures,
            [.color]
        )
    }

    func testSettingTheSameFeatureValueIsANoOp() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onFeaturesChange = { changes += 1 }

        XCTAssertTrue(store.setFeature(.focus, enabled: true))
        XCTAssertEqual(changes, 0)

        store.setFeature(.focus, enabled: false)
        XCTAssertTrue(store.setFeature(.focus, enabled: false))
        XCTAssertEqual(changes, 1)
    }

    func testStoredUnknownFeaturesAreIgnored() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set(["focus", "unknown"], forKey: "Bento.enabledFeatures")

        let store = SettingsStore(defaults: defaults)

        XCTAssertEqual(store.enabledFeatures, [.focus])
        XCTAssertEqual(
            defaults.stringArray(forKey: "Bento.enabledFeatures"),
            ["focus"]
        )
    }

    func testStoredEmptyFeatureListFallsBackToAllModules() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set([], forKey: "Bento.enabledFeatures")

        let store = SettingsStore(defaults: defaults)

        XCTAssertEqual(store.enabledFeatures, Set(AppFeature.allCases))
        XCTAssertEqual(
            Set(defaults.stringArray(forKey: "Bento.enabledFeatures") ?? []),
            Set(AppFeature.allCases.map(\.rawValue))
        )
    }

    func testFeatureMetadataIsComplete() {
        XCTAssertEqual(
            AppFeature.allCases.map(\.title),
            ["Focus", "Awake", "Devices", "Color"]
        )
        for feature in AppFeature.allCases {
            XCTAssertFalse(feature.summary.isEmpty, "\(feature) has no summary")
        }
    }

    func testDisablingFocusStopsTheTimerAndSleepAssertion() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = SettingsStore(defaults: defaults)
        let assertion = FeatureSleepAssertion()
        let model = AppModel(
            usb: USBModel(devices: []),
            sleepAssertion: assertion,
            settings: settings,
            color: ColorModel(defaults: defaults)
        )
        model.pomodoro.setDuration(minutes: 5)
        model.pomodoro.cyclesCompleted = 2
        model.pomodoro.start()
        XCTAssertTrue(model.pomodoro.isRunning)
        XCTAssertTrue(assertion.active)

        settings.setFeature(.focus, enabled: false)

        XCTAssertFalse(model.pomodoro.isRunning)
        XCTAssertEqual(model.pomodoro.phase, .focus)
        XCTAssertEqual(model.pomodoro.cyclesCompleted, 0)
        XCTAssertFalse(assertion.active)
    }

    func testDisablingAwakeReleasesAssertionsAndReenablingRestoresFocusAssertion() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = SettingsStore(defaults: defaults)
        let assertion = FeatureSleepAssertion()
        let model = AppModel(
            usb: USBModel(devices: []),
            sleepAssertion: assertion,
            settings: settings,
            color: ColorModel(defaults: defaults)
        )
        model.awake.setDuration(30)
        XCTAssertTrue(assertion.active)

        settings.setFeature(.awake, enabled: false)
        XCTAssertFalse(model.awake.isOn)
        XCTAssertFalse(assertion.active)

        // Focus keeps running while Awake is off, but holds no sleep assertion.
        model.pomodoro.start()
        XCTAssertTrue(model.pomodoro.isRunning)
        XCTAssertFalse(assertion.active)

        settings.setFeature(.awake, enabled: true)
        XCTAssertTrue(model.awake.focusActive)
        XCTAssertTrue(assertion.active)

        model.pomodoro.pause()
        XCTAssertFalse(assertion.active)
    }

    func testDisablingColorPreservesTheColorLibrary() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = SettingsStore(defaults: defaults)
        let color = ColorModel(defaults: defaults)
        let model = AppModel(
            usb: USBModel(devices: []),
            sleepAssertion: NoopSleepAssertion(),
            settings: settings,
            color: color
        )
        let swatch = BentoColor(hex: "#3E6F8E")!
        model.color.select(swatch)
        model.color.pin(swatch)

        settings.setFeature(.color, enabled: false)

        XCTAssertEqual(model.color.current, swatch)
        XCTAssertEqual(model.color.pinned.count, 1)
        XCTAssertEqual(ColorModel(defaults: defaults).pinned.count, 1)
    }
}
