import XCTest
@testable import BentoCore

private final class ResetSleepAssertion: SleepAsserting {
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
private final class ResetLoginItemController: LoginItemControlling {
    var status: LoginItemStatus = .enabled
    private(set) var unregisterCount = 0

    func register() throws {
        status = .enabled
    }

    func unregister() throws {
        unregisterCount += 1
        status = .notRegistered
    }

    func openSystemSettings() {}
}

@MainActor
final class ResetTests: XCTestCase {
    private func makeDefaults() -> (UserDefaults, String) {
        let name = "BentoTests.Reset.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return (defaults, name)
    }

    func testResetAllClearsSettingsColorsHotKeysLanguageAndLoginItem() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = SettingsStore(defaults: defaults)
        settings.completeSetup()
        settings.appearance = .native
        settings.theme = .dark
        settings.themePreset = .ember
        settings.showPanelOnLaunch = true
        settings.focusPresets = [4, 8, 12]
        settings.completionSound = "Ping"
        settings.glassDarkening = 0.5
        settings.breakMinutes = 8
        settings.longBreakMinutes = 20
        settings.longBreakEvery = 2
        settings.autoStartFocus = true
        settings.setFeature(.devices, enabled: false)
        settings.setHotKey(
            HotKeyShortcut(keyCode: 2, modifiers: [.command, .option]),
            for: .openBento
        )
        settings.setHotKey(nil, for: .focus)
        settings.activeSettingsPage = .focusBreaks
        settings.activePresetSlot = 2
        LanguagePreference.apply(.russian, in: defaults)

        let color = ColorModel(defaults: defaults)
        let swatch = BentoColor(hex: "#C24A25")!
        color.select(swatch)
        color.pin(swatch)
        color.rename(id: color.pinned[0].id, to: "Persimmon")

        let assertion = ResetSleepAssertion()
        let loginItem = LoginItemModel(controller: ResetLoginItemController())
        let model = AppModel(
            usb: USBModel(devices: USBDevice.mock),
            sleepAssertion: assertion,
            settings: settings,
            color: color,
            volumeProvider: { [USBVolume.mock] }
        )
        model.loginItem = loginItem

        var visualChanges = 0
        var featureChanges = 0
        var hotKeyChanges = 0
        settings.onVisualChange = { visualChanges += 1 }
        settings.onFeaturesChange = { featureChanges += 1 }
        settings.onHotKeysChange = { hotKeyChanges += 1 }

        model.pomodoro.setDuration(minutes: 5)
        model.pomodoro.start()
        model.pomodoro.cyclesCompleted = 3
        model.awake.setDuration(30)
        model.expandedDeviceIDs = ["hub"]
        model.notice = PanelNotice(title: "USB connected", body: "SSD", symbol: "cable.cable")

        XCTAssertTrue(loginItem.isEnabled)
        XCTAssertTrue(assertion.active)
        XCTAssertTrue(model.pomodoro.isRunning)

        model.resetAll()

        XCTAssertEqual(visualChanges, 1)
        XCTAssertEqual(featureChanges, 1)
        XCTAssertEqual(hotKeyChanges, 1)
        XCTAssertEqual(loginItem.status, .notRegistered)
        XCTAssertFalse(loginItem.isEnabled)

        XCTAssertEqual(settings.appearance, .bento)
        XCTAssertEqual(settings.theme, .system)
        XCTAssertEqual(settings.themePreset, .paper)
        XCTAssertFalse(settings.showPanelOnLaunch)
        XCTAssertEqual(settings.focusPresets, SettingsStore.defaultPresets)
        XCTAssertEqual(settings.completionSound, SettingsStore.defaultSoundName)
        XCTAssertEqual(settings.glassDarkening, SettingsStore.defaultGlassDarkening)
        XCTAssertEqual(settings.breakMinutes, 5)
        XCTAssertEqual(settings.longBreakMinutes, 15)
        XCTAssertEqual(settings.longBreakEvery, 4)
        XCTAssertFalse(settings.autoStartFocus)
        XCTAssertEqual(settings.enabledFeatures, Set(AppFeature.allCases))
        XCTAssertEqual(settings.activeSettingsPage, .overview)
        XCTAssertEqual(settings.activePresetSlot, 0)
        XCTAssertFalse(settings.hasCompletedSetup)
        XCTAssertEqual(settings.hotKey(for: .focus), SettingsStore.defaultHotKeys[.focus])
        XCTAssertEqual(settings.hotKey(for: .color), SettingsStore.defaultHotKeys[.color])
        XCTAssertNil(settings.hotKey(for: .openBento))
        XCTAssertTrue(settings.hotKeyRegistrationFailures.isEmpty)

        XCTAssertEqual(LanguagePreference.current(in: defaults), .system)
        let persisted = defaults.persistentDomain(forName: name)
        XCTAssertNil(persisted?[LanguagePreference.appleLanguagesKey])
        XCTAssertNil(persisted?[LanguagePreference.defaultsKey])
        XCTAssertEqual(defaults.object(forKey: "Bento.hasCompletedSetup") as? Bool, false)
        XCTAssertNil(defaults.object(forKey: "Bento.themePreset"))
        XCTAssertNil(defaults.object(forKey: "Bento.enabledFeatures"))
        XCTAssertNil(defaults.object(forKey: "Bento.hotKeys"))
        XCTAssertNil(defaults.object(forKey: "Bento.hotKeysConfigured"))

        XCTAssertNil(model.color.current)
        XCTAssertTrue(model.color.pinned.isEmpty)
        XCTAssertTrue(model.color.recents.isEmpty)
        let reloadedColor = ColorModel(defaults: defaults)
        XCTAssertNil(reloadedColor.current)
        XCTAssertTrue(reloadedColor.pinned.isEmpty)
        XCTAssertTrue(reloadedColor.recents.isEmpty)

        XCTAssertFalse(model.pomodoro.isRunning)
        XCTAssertEqual(model.pomodoro.phase, .focus)
        XCTAssertEqual(model.pomodoro.focusMinutes, 25)
        XCTAssertEqual(model.pomodoro.remaining, 25 * 60)
        XCTAssertEqual(model.pomodoro.cyclesCompleted, 0)
        XCTAssertFalse(model.awake.isOn)
        XCTAssertFalse(model.awake.manualActive)
        XCTAssertFalse(model.awake.focusActive)
        XCTAssertEqual(model.awake.durationMinutes, 30)
        XCTAssertFalse(assertion.active)

        XCTAssertTrue(model.expandedDeviceIDs.isEmpty)
        XCTAssertNil(model.notice)
        XCTAssertFalse(model.isEjectingAny)

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertFalse(reloaded.hasCompletedSetup)
        XCTAssertEqual(reloaded.enabledFeatures, Set(AppFeature.allCases))
        XCTAssertEqual(reloaded.appearance, .bento)
        XCTAssertEqual(reloaded.themePreset, .paper)
        XCTAssertEqual(reloaded.hotKey(for: .focus), SettingsStore.defaultHotKeys[.focus])
        XCTAssertNil(reloaded.hotKey(for: .openBento))
    }

    func testAwakeResetStopsTimersAndReleasesAssertion() {
        let assertion = ResetSleepAssertion()
        let awake = AwakeModel(assertion: assertion, automaticallyTicks: false)
        awake.setInfinite()
        awake.setFocusActive(true)

        XCTAssertTrue(assertion.active)
        XCTAssertTrue(awake.isOn)

        awake.reset()

        XCTAssertFalse(awake.isOn)
        XCTAssertFalse(awake.manualActive)
        XCTAssertFalse(awake.focusActive)
        XCTAssertFalse(awake.isScheduled)
        XCTAssertEqual(awake.remaining, 0)
        XCTAssertEqual(awake.durationMinutes, 30)
        XCTAssertFalse(assertion.active)
    }

    func testColorResetRemovesPersistedLibrary() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let color = ColorModel(defaults: defaults)
        let swatch = BentoColor(hex: "#3E6F8E")!
        color.select(swatch)
        color.pin(swatch)
        color.rename(id: color.pinned[0].id, to: "Harbor")
        XCTAssertNotNil(defaults.data(forKey: "Bento.colorLibrary.v1"))

        color.reset()

        XCTAssertNil(color.current)
        XCTAssertTrue(color.pinned.isEmpty)
        XCTAssertTrue(color.recents.isEmpty)
        XCTAssertNil(defaults.data(forKey: "Bento.colorLibrary.v1"))
        XCTAssertTrue(ColorModel(defaults: defaults).exportEntries.isEmpty)
    }
}
