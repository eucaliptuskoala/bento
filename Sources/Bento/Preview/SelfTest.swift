import AppKit
import BentoCore
import SwiftUI
import UserNotifications

@MainActor
final class SelfTestDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var controller: StatusItemController?
    private var failures: [String] = []
    private var testDefaults: UserDefaults?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let suiteName = "Bento.SelfTest"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defaults.removePersistentDomain(forName: suiteName)
        testDefaults = defaults

        let settings = SettingsStore(defaults: defaults)
        let model = AppModel(
            usb: USBModel(devices: USBDevice.mock),
            sleepAssertion: SleepAssertion(),
            settings: settings,
            color: ColorModel(defaults: defaults),
            volumeProvider: { [USBVolume.mock] },
            ejector: PreviewDiskEjector()
        )
        model.loginItem = LoginItemModel(controller: PreviewLoginItemController())
        model.updater = UpdaterSettingsModel(updater: PreviewUpdaterController())
        self.model = model

        let controller = StatusItemController(model: model, animatesPopover: false)
        self.controller = controller

        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.controller?.show()
            }
        }

        Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.runChecks()
            }
        }
    }

    private func runChecks() {
        guard let model, let controller, let testDefaults else {
            print("SELF-TEST FAILED")
            print(" - test state missing")
            exit(1)
        }
        let settings = model.settings

        if !controller.debugIsPopoverShown {
            controller.show()
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        }
        if !controller.debugIsPopoverShown {
            failures.append("popover did not open")
        }
        print("debug: appActive=\(NSApp.isActive) buttonWindow=\(controller.debugButtonWindow != nil) windowVisible=\(controller.debugButtonWindow?.isVisible ?? false) popover=\(controller.debugIsPopoverShown)")

        checkSettings(settings, defaults: testDefaults)
        checkPanelAppearance(settings, controller: controller)
        checkTheme(settings, controller: controller)
        checkThemePresets(settings, controller: controller)
        checkPanelSizing(model, controller: controller)
        checkDurationRange(model)
        checkTimer(model, controller: controller)
        checkAwake(model)
        checkPhaseFinish(model)
        checkBreakSettings(model, defaults: testDefaults)
        checkBreakPhases(model)
        checkExtend(model)
        checkAwakeUntil(model)
        checkUSB(model)
        checkNotificationDecisions()
        checkSettingsPane(model, controller: controller)
        checkSettingsPagesFit()
        checkColorPane(model, controller: controller, defaults: testDefaults)
        checkNoticeSurfaces(model, controller: controller)

        checkHotKeys(settings, defaults: testDefaults)
        checkSetupAndAbout()
        checkReset(model, controller: controller, defaults: testDefaults)

        let pill = StatusPill.image(
            text: model.pomodoro.timeText,
            dimmed: false,
            appearance: NSAppearance(named: .aqua) ?? NSApp.effectiveAppearance
        )
        if pill.size.width < 30 || pill.size.height < 10 {
            failures.append("status pill has invalid size")
        }

        if !SettingsStore.availableSoundNames.contains("Glass") {
            failures.append("Glass sound is not available")
        }

        if failures.isEmpty {
            print("SELF-TEST OK")
            print("popover: \(controller.debugIsPopoverShown ? "shown" : "closed")")
            print("panel: \(Int(controller.debugPopoverSize.width))x\(Int(controller.debugPopoverSize.height))")
            print("timer: \(model.pomodoro.timeText)")
            print("pill: \(Int(pill.size.width))x\(Int(pill.size.height))")
            exit(0)
        } else {
            print("SELF-TEST FAILED")
            for failure in failures {
                print(" - \(failure)")
            }
            exit(1)
        }
    }

    private func checkSettings(_ settings: SettingsStore, defaults: UserDefaults) {
        if settings.focusPresets != SettingsStore.defaultPresets {
            failures.append("unexpected default presets: \(settings.focusPresets)")
        }
        if settings.completionSound != SettingsStore.defaultSoundName {
            failures.append("unexpected default sound: \(settings.completionSound)")
        }
        if settings.appearance != .bento {
            failures.append("unexpected default appearance: \(settings.appearance)")
        }
        if settings.theme != .system {
            failures.append("theme should default to system")
        }
        if settings.showPanelOnLaunch {
            failures.append("show panel on launch should default to false")
        }
        if abs(settings.glassDarkening - SettingsStore.defaultGlassDarkening) > 0.0001 {
            failures.append("glass darkening should default to \(SettingsStore.defaultGlassDarkening)")
        }
        if settings.breakMinutes != 5
            || settings.longBreakMinutes != 15
            || settings.longBreakEvery != 4 {
            failures.append(
                "unexpected break defaults: \(settings.breakMinutes)/\(settings.longBreakMinutes)/\(settings.longBreakEvery)"
            )
        }
        if settings.autoStartFocus {
            failures.append("auto-start focus should default to false")
        }
        if settings.themePreset != .paper {
            failures.append("theme preset should default to Paper: \(settings.themePreset)")
        }
        if settings.activeSettingsPage != .overview {
            failures.append("settings should open on the overview")
        }
        if settings.hasCompletedSetup {
            failures.append("fresh install should show first-run setup")
        }
        if settings.enabledFeatures != Set(AppFeature.allCases) {
            failures.append("all modules should be enabled by default")
        }

        settings.activeSettingsPage = .focusBreaks
        let reloadedPage = SettingsStore(defaults: defaults)
        if reloadedPage.activeSettingsPage != .overview {
            failures.append("settings page should not persist")
        }
        settings.activeSettingsPage = .overview

        settings.themePreset = .ember
        let reloadedPreset = SettingsStore(defaults: defaults)
        if reloadedPreset.themePreset != .ember {
            failures.append("theme preset did not persist: \(reloadedPreset.themePreset)")
        }
        if Theme.preset != .ember {
            failures.append("theme preset did not reach the theme layer: \(Theme.preset)")
        }
        settings.themePreset = .paper

        settings.showPanelOnLaunch = true
        settings.glassDarkening = 0.5
        settings.appearance = .native

        let reloadedPreferences = SettingsStore(defaults: defaults)
        if !reloadedPreferences.showPanelOnLaunch {
            failures.append("show panel on launch did not persist")
        }
        if abs(reloadedPreferences.glassDarkening - 0.5) > 0.0001 {
            failures.append("glass darkening did not persist: \(reloadedPreferences.glassDarkening)")
        }
        if reloadedPreferences.appearance != .native {
            failures.append("appearance did not persist: \(reloadedPreferences.appearance)")
        }

        settings.glassDarkening = 2
        if settings.glassDarkening != 1 {
            failures.append("glass darkening was not clamped: \(settings.glassDarkening)")
        }
        settings.glassDarkening = SettingsStore.defaultGlassDarkening
        settings.showPanelOnLaunch = false
        settings.appearance = .bento

        settings.focusPresets = [4, 8, 12]
        let reloaded = SettingsStore(defaults: defaults)
        if reloaded.focusPresets != [4, 8, 12] {
            failures.append("presets did not persist: \(reloaded.focusPresets)")
        }

        settings.completionSound = "Ping"
        let reloadedSound = SettingsStore(defaults: defaults)
        if reloadedSound.completionSound != "Ping" {
            failures.append("sound did not persist: \(reloadedSound.completionSound)")
        }
        settings.completionSound = SettingsStore.defaultSoundName
        settings.focusPresets = SettingsStore.defaultPresets
    }

    private func checkPanelAppearance(_ settings: SettingsStore, controller: StatusItemController) {
        controller.debugClosePopover()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        let systemAppearance = NSApp.effectiveAppearance
            .bestMatch(from: [.darkAqua, .aqua])

        settings.appearance = .bento
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        controller.show()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if !controller.debugIsPopoverShown {
            failures.append("panel did not reopen in bento appearance")
        }
        if Theme.style != .bento {
            failures.append("bento appearance did not set the paper theme")
        }
        if NSApp.appearance != nil {
            failures.append("bento appearance forced an app appearance")
        }
        if controller.debugPanelAppearanceName != systemAppearance {
            failures.append("bento panel does not follow the system appearance")
        }

        // Switch while the popover is open: the hosting view must re-theme in place.
        settings.appearance = .native
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if !controller.debugIsPopoverShown {
            failures.append("panel closed during a live appearance switch")
        }
        if Theme.style != .native {
            failures.append("macOS appearance did not set the glass theme")
        }
        if NSApp.appearance != nil {
            failures.append("macOS appearance forced an app appearance")
        }
        if controller.debugPanelAppearanceName != systemAppearance {
            failures.append("macOS panel does not follow the system appearance")
        }

        settings.appearance = .bento
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        if !controller.debugIsPopoverShown {
            failures.append("panel closed while restoring bento appearance")
        }
        if Theme.style != .bento {
            failures.append("bento appearance did not restore the paper theme")
        }
        if NSApp.appearance != nil {
            failures.append("bento appearance did not clear the app appearance")
        }
    }

    private func checkTheme(_ settings: SettingsStore, controller: StatusItemController) {
        let systemAppearance = NSApp.effectiveAppearance
            .bestMatch(from: [.darkAqua, .aqua])

        settings.theme = .light
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if NSApp.appearance?.name != .aqua {
            failures.append("light theme did not force the aqua appearance")
        }
        if controller.debugPanelAppearanceName != .aqua {
            failures.append("panel did not follow the light theme")
        }

        settings.theme = .dark
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if NSApp.appearance?.name != .darkAqua {
            failures.append("dark theme did not force the dark aqua appearance")
        }
        if controller.debugPanelAppearanceName != .darkAqua {
            failures.append("panel did not follow the dark theme")
        }

        // The native surface follows macOS and ignores the Bento theme override.
        let previousAppearance = settings.appearance
        settings.appearance = previousAppearance == .native ? .bento : .native
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        if settings.theme != .dark {
            failures.append("style switch reset the theme")
        }
        if NSApp.appearance != nil {
            failures.append("native appearance kept the Bento theme override")
        }
        if controller.debugPanelAppearanceName != systemAppearance {
            failures.append("native panel did not follow the system appearance")
        }
        settings.appearance = previousAppearance
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        if NSApp.appearance?.name != .darkAqua {
            failures.append("returning to Bento did not restore its theme")
        }

        settings.theme = .system
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if NSApp.appearance != nil {
            failures.append("system theme did not clear the app appearance")
        }
        if controller.debugPanelAppearanceName != systemAppearance {
            failures.append("panel did not return to the system appearance")
        }
    }

    private func checkThemePresets(_ settings: SettingsStore, controller: StatusItemController) {
        let previousPreset = settings.themePreset
        let wasShown = controller.debugIsPopoverShown

        for preset in ThemePreset.allCases {
            settings.themePreset = preset
            RunLoop.main.run(until: Date().addingTimeInterval(0.12))
            if settings.themePreset != preset {
                failures.append("preset did not stick: \(preset)")
            }
            if Theme.preset != preset {
                failures.append("preset did not reach the theme layer: \(Theme.preset) vs \(preset)")
            }
            if wasShown && !controller.debugIsPopoverShown {
                failures.append("popover closed while switching to \(preset)")
            }
        }

        // Native glass ignores presets but keeps the choice for returning to Bento.
        settings.appearance = .native
        settings.themePreset = .nord
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        if Theme.style != .native || Theme.preset != .nord {
            failures.append("native mode lost the stored preset")
        }
        settings.appearance = .bento
        settings.themePreset = previousPreset
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        if Theme.style != .bento || Theme.preset != previousPreset {
            failures.append("returning to Bento did not restore the preset")
        }
    }

    private func checkPanelSizing(_ model: AppModel, controller: StatusItemController) {
        let expected = NSSize(
            width: PanelMetrics.width,
            height: PanelMetrics.panelHeight(for: model)
        )
        if abs(controller.debugPopoverSize.width - expected.width) > 1
            || abs(controller.debugPopoverSize.height - expected.height) > 1 {
            failures.append(
                "panel size \(controller.debugPopoverSize) does not match \(expected)"
            )
        }

        model.usb.devices = []
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        let emptyHeight = PanelMetrics.panelHeight(for: model)
        if abs(controller.debugPopoverSize.height - emptyHeight) > 1 {
            failures.append("panel did not shrink without devices")
        }
        if let frame = controller.debugPopoverWindowFrame {
            let chrome = frame.width - PanelMetrics.width
            if abs(frame.height - chrome - emptyHeight) > 2 {
                failures.append("popover window did not resize: \(frame.size)")
            }
        }

        model.usb.devices = [USBDevice.mock[1]]
        model.toggleExpansion("hub")
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let expandedHeight = PanelMetrics.panelHeight(for: model)
        if abs(controller.debugPopoverSize.height - expandedHeight) > 1 {
            failures.append("panel did not grow for an expanded hub")
        }
        if let frame = controller.debugPopoverWindowFrame {
            let chrome = frame.width - PanelMetrics.width
            if abs(frame.height - chrome - expandedHeight) > 2 {
                failures.append("popover window did not grow: \(frame.size)")
            }
        }
        model.toggleExpansion("hub")
        model.usb.devices = []

        // Module toggles shrink the panel, preserve data and restore cleanly.
        let settings = model.settings
        let allEnabledHeight = PanelMetrics.panelHeight(for: model)

        if !settings.setFeature(.awake, enabled: false) {
            failures.append("awake could not be disabled")
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let awakeOffHeight = PanelMetrics.panelHeight(for: model)
        if awakeOffHeight >= allEnabledHeight {
            failures.append("disabling awake did not shrink the panel")
        }
        if abs(controller.debugPopoverSize.height - awakeOffHeight) > 1 {
            failures.append("panel did not resize after hiding awake")
        }
        settings.setFeature(.awake, enabled: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if abs(controller.debugPopoverSize.height - allEnabledHeight) > 1 {
            failures.append("panel did not restore after enabling awake")
        }

        let crowdedDevices = (0..<5).map { index in
            USBDevice(
                id: "self-test-device-\(index)",
                name: "USB Device \(index)",
                subtitle: "Device",
                symbol: "cable.connector"
            )
        }
        model.usb.devices = crowdedDevices
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let devicesOnHeight = PanelMetrics.panelHeight(for: model)
        if !PanelMetrics.devicesNeedScrolling(model) {
            failures.append("crowded device list should scroll")
        }
        settings.setFeature(.devices, enabled: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if model.usb.devices != crowdedDevices {
            failures.append("hiding devices discarded the device list")
        }
        if PanelMetrics.devicesNeedScrolling(model) {
            failures.append("hidden device list should not scroll")
        }
        let devicesOffHeight = PanelMetrics.panelHeight(for: model)
        if devicesOffHeight >= devicesOnHeight {
            failures.append("disabling devices did not shrink the panel")
        }
        if abs(controller.debugPopoverSize.height - devicesOffHeight) > 1 {
            failures.append("panel did not resize after hiding devices")
        }
        settings.setFeature(.devices, enabled: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if abs(controller.debugPopoverSize.height - devicesOnHeight) > 1 {
            failures.append("panel did not restore after enabling devices")
        }
        if settings.enabledFeatures != Set(AppFeature.allCases) {
            failures.append("module toggles did not restore all modules")
        }
        model.usb.devices = []
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    private func checkDurationRange(_ model: AppModel) {
        let engine = model.pomodoro
        engine.setDuration(minutes: 0)
        if engine.focusMinutes != 1 || engine.timeText != "01:00" {
            failures.append("duration lower bound is wrong: \(engine.timeText)")
        }
        engine.setDuration(minutes: 500)
        if engine.focusMinutes != 120 || engine.timeText != "2:00:00" {
            failures.append("duration upper bound is wrong: \(engine.timeText)")
        }
        engine.setDuration(minutes: 5)
    }

    private func checkTimer(_ model: AppModel, controller: StatusItemController) {
        model.pomodoro.setDuration(minutes: 5)
        if model.pomodoro.timeText != "05:00" {
            failures.append("unexpected duration: \(model.pomodoro.timeText)")
        }

        model.pomodoro.start()
        RunLoop.main.run(until: Date().addingTimeInterval(1.2))

        if !model.pomodoro.isRunning {
            failures.append("timer is not running")
        }
        if model.pomodoro.remaining >= 5 * 60 {
            failures.append("timer did not tick")
        }

        let positioning = controller.debugPositioningRect
        let buttonBounds = controller.debugButtonBounds
        if abs(positioning.width - buttonBounds.width) > 0.5
            || abs(positioning.height - buttonBounds.height) > 0.5 {
            failures.append("popover did not follow the status item")
        }

        let heldIconWidth = controller.debugStatusImageWidth
        controller.debugClosePopover()
        RunLoop.main.run(until: Date().addingTimeInterval(0.9))
        if controller.debugStatusImageWidth <= heldIconWidth + 2 {
            failures.append("status icon did not switch to the timer pill after closing")
        }

        model.pomodoro.pause()
        let pausedRemaining = model.pomodoro.remaining
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))

        if abs(model.pomodoro.remaining - pausedRemaining) > 0.01 {
            failures.append("timer moved while paused")
        }

        model.pomodoro.reset()
        if model.pomodoro.timeText != "05:00" {
            failures.append("reset failed: \(model.pomodoro.timeText)")
        }
    }

    private func checkAwake(_ model: AppModel) {
        model.awake.setDuration(1)
        if !model.awake.debugAssertionActive {
            failures.append("awake assertion not acquired")
        }
        model.awake.turnOffManual()
        if model.awake.debugAssertionActive {
            failures.append("awake assertion not released")
        }

        model.pomodoro.start()
        if !model.awake.debugAssertionActive {
            failures.append("focus did not acquire awake assertion")
        }
        model.pomodoro.pause()
        if model.awake.debugAssertionActive {
            failures.append("pausing focus did not release awake assertion")
        }
        model.pomodoro.reset()
    }

    private func checkPhaseFinish(_ model: AppModel) {
        var finishedPhases: [PomodoroEngine.Phase] = []
        model.onPhaseFinished = { finishedPhases.append($0) }
        model.pomodoro.setDuration(minutes: 5)
        model.pomodoro.remaining = 0.2
        model.pomodoro.start()
        RunLoop.main.run(until: Date().addingTimeInterval(1.0))
        if finishedPhases.isEmpty {
            failures.append("phase finish callback did not fire")
        }
        if model.pomodoro.phase != .breakTime {
            failures.append("focus did not roll into break")
        }
        model.pomodoro.reset()
    }

    private func checkBreakSettings(_ model: AppModel, defaults: UserDefaults) {
        let settings = model.settings
        settings.breakMinutes = 8
        settings.longBreakMinutes = 20
        settings.longBreakEvery = 2
        settings.autoStartFocus = true

        let engine = model.pomodoro
        if engine.breakMinutes != 8
            || engine.longBreakMinutes != 20
            || engine.longBreakEvery != 2
            || !engine.autoStartFocus {
            failures.append("break settings did not reach the engine")
        }

        let reloaded = SettingsStore(defaults: defaults)
        if reloaded.breakMinutes != 8
            || reloaded.longBreakMinutes != 20
            || reloaded.longBreakEvery != 2
            || !reloaded.autoStartFocus {
            failures.append("break settings did not persist")
        }

        settings.breakMinutes = 99
        if settings.breakMinutes != 60 {
            failures.append("short break was not clamped: \(settings.breakMinutes)")
        }
        settings.longBreakMinutes = 500
        if settings.longBreakMinutes != 120 {
            failures.append("long break was not clamped: \(settings.longBreakMinutes)")
        }
        settings.longBreakEvery = 1
        if settings.longBreakEvery != 2 {
            failures.append("long break cadence was not clamped: \(settings.longBreakEvery)")
        }

        settings.breakMinutes = 5
        settings.longBreakMinutes = 15
        settings.longBreakEvery = 4
        settings.autoStartFocus = false

        if engine.breakMinutes != 5
            || engine.longBreakMinutes != 15
            || engine.longBreakEvery != 4
            || engine.autoStartFocus {
            failures.append("break settings did not reset")
        }
    }

    private func checkBreakPhases(_ model: AppModel) {
        let engine = model.pomodoro
        engine.reset()
        engine.resetCycles()
        engine.configure(
            breakMinutes: 1,
            longBreakMinutes: 3,
            longBreakEvery: 2,
            autoStartFocus: false
        )
        engine.setDuration(minutes: 1)

        engine.skipPhase()
        if engine.phase != .breakTime
            || engine.currentBreakIsLong
            || engine.remaining != 60 {
            failures.append("the first break should be short")
        }

        engine.skipPhase()
        if engine.phase != .focus || engine.isRunning {
            failures.append("a break should return to a stopped focus without auto-start")
        }

        engine.skipPhase()
        if engine.phase != .breakTime
            || !engine.currentBreakIsLong
            || engine.remaining != 180 {
            failures.append("the second focus should roll into a long break")
        }
        engine.reset()
        engine.resetCycles()
        engine.configure(
            breakMinutes: model.settings.breakMinutes,
            longBreakMinutes: model.settings.longBreakMinutes,
            longBreakEvery: model.settings.longBreakEvery,
            autoStartFocus: model.settings.autoStartFocus
        )
    }

    private func checkExtend(_ model: AppModel) {
        let engine = model.pomodoro
        engine.reset()
        engine.setDuration(minutes: 5)
        engine.start()
        engine.extend(by: 5)

        if abs(engine.totalSeconds - 600) > 0.1 {
            failures.append("extend did not grow the phase total: \(engine.totalSeconds)")
        }
        if engine.remaining < 590 {
            failures.append("extend did not add time while running: \(engine.remaining)")
        }

        engine.pause()
        let paused = engine.remaining
        engine.extend(by: 5)
        if abs(engine.remaining - (paused + 300)) > 0.1 {
            failures.append("extend did not add time while paused")
        }
        if abs(engine.totalSeconds - 900) > 0.1 {
            failures.append("paused extend did not grow the phase total")
        }
        engine.reset()
    }

    private func checkAwakeUntil(_ model: AppModel) {
        let awake = model.awake
        let target = Calendar.current.date(
            byAdding: .minute,
            value: 90,
            to: Date()
        )!

        awake.setUntil(target)
        if !awake.isScheduled || !awake.manualActive {
            failures.append("awake until did not schedule a deadline")
        }
        if !awake.debugAssertionActive {
            failures.append("awake until did not acquire the assertion")
        }
        if !awake.statusText.hasPrefix(L10n.t("until") + " ") {
            failures.append("awake until status is wrong: \(awake.statusText)")
        }

        awake.turnOffManual()
        if awake.debugAssertionActive || awake.isScheduled {
            failures.append("awake until did not turn off")
        }
    }

    private func checkUSB(_ model: AppModel) {
        model.usb.devices = USBDevice.mock
        model.refreshVolumes()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        if !model.hasEjectableVolumes {
            failures.append("no ejectable USB volume was matched")
        }
        if !model.canEject(deviceID: "ssd") {
            failures.append("the mock SSD is not ejectable")
        }
        if model.canEject(deviceID: "keyboard") {
            failures.append("a non-storage device is ejectable")
        }

        var report: EjectReport?
        Task { report = await model.eject(deviceID: "ssd") }
        let deadline = Date().addingTimeInterval(2)
        while report == nil && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        if report?.isSuccess != true {
            failures.append("single-device eject failed: \(String(describing: report))")
        }

        var allReport: EjectReport?
        Task { allReport = await model.ejectAll() }
        let allDeadline = Date().addingTimeInterval(2)
        while allReport == nil && Date() < allDeadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        if allReport?.isSuccess != true {
            failures.append("eject all failed: \(String(describing: allReport))")
        }
    }

    private func checkHotKeys(_ settings: SettingsStore, defaults: UserDefaults) {
        let focusDefault = HotKeyShortcut(keyCode: 49, modifiers: [.control, .option])
        let colorDefault = HotKeyShortcut(keyCode: 8, modifiers: [.control, .option])

        if settings.hotKey(for: .focus) != focusDefault
            || settings.hotKey(for: .color) != colorDefault
            || settings.hotKey(for: .openBento) != nil {
            failures.append("unexpected default hotkeys")
        }
        if !HotKeyDisplay.string(for: focusDefault).hasPrefix("⌃⌥") {
            failures.append("hotkey display is missing modifiers")
        }

        let conflict = settings.setHotKey(focusDefault, for: .color)
        if conflict != .conflict(.focus) {
            failures.append("hotkey conflict was not detected: \(String(describing: conflict))")
        }
        if settings.hotKey(for: .color) != colorDefault {
            failures.append("a conflicting shortcut overwrote the existing binding")
        }
        let conflictMessage = HotKeyRecorderController.message(for: .conflict(.focus))
        if !conflictMessage.contains(L10n.t("Toggle focus")) {
            failures.append("hotkey conflict message is missing the other action: \(conflictMessage)")
        }
        if settings.setHotKey(
            HotKeyShortcut(keyCode: 11, modifiers: [.shift]),
            for: .openBento
        ) != .modifiersRequired {
            failures.append("a shortcut without a global modifier was accepted")
        }

        func bindings(enabled features: Set<AppFeature>) -> [HotKeyManager.Binding] {
            HotKeyAction.allCases.compactMap { action -> HotKeyManager.Binding? in
                guard action.isAvailable(in: features),
                      let shortcut = settings.hotKey(for: action) else { return nil }
                return HotKeyManager.Binding(
                    action: action,
                    keyCode: shortcut.keyCode,
                    modifiers: shortcut.modifiers.rawValue,
                    handler: {}
                )
            }
        }

        let manager = HotKeyManager()
        let failuresByAction = manager.update(
            bindings: bindings(enabled: settings.enabledFeatures)
        )
        if !manager.isRegistered(.focus) {
            failures.append("focus hotkey could not be registered: \(String(describing: failuresByAction[.focus]))")
        }
        if !manager.isRegistered(.color) {
            failures.append("color hotkey could not be registered: \(String(describing: failuresByAction[.color]))")
        }
        if manager.isRegistered(.openBento) {
            failures.append("open Bento should be unbound by default")
        }

        let openShortcut = HotKeyShortcut(keyCode: 11, modifiers: [.control, .option])
        if let error = settings.setHotKey(openShortcut, for: .openBento) {
            failures.append("open Bento shortcut was rejected: \(error)")
        }
        let reloaded = SettingsStore(defaults: defaults)
        if reloaded.hotKey(for: .openBento) != openShortcut {
            failures.append("custom shortcut did not persist by key code")
        }
        if settings.hotKey(for: .focus) != focusDefault {
            failures.append("setting one shortcut changed another")
        }

        _ = manager.update(bindings: bindings(enabled: settings.enabledFeatures))
        if !manager.isRegistered(.openBento) {
            failures.append("open Bento hotkey could not be registered")
        }

        let colorDisabled: Set<AppFeature> = [.focus, .devices]
        _ = manager.update(bindings: bindings(enabled: colorDisabled))
        if manager.isRegistered(.color) {
            failures.append("disabled module hotkey stayed registered")
        }
        if !manager.isRegistered(.focus) || !manager.isRegistered(.openBento) {
            failures.append("other hotkeys were dropped with a disabled module")
        }

        settings.resetHotKeys()
        let reset = SettingsStore(defaults: defaults)
        if settings.hotKey(for: .openBento) != nil
            || settings.hotKey(for: .focus) != focusDefault
            || settings.hotKey(for: .color) != colorDefault
            || reset.hotKey(for: .openBento) != nil
            || reset.hotKey(for: .focus) != focusDefault {
            failures.append("resetting hotkeys did not restore defaults")
        }

        _ = manager.update(bindings: [])
        if manager.isRegistered(.focus)
            || manager.isRegistered(.color)
            || manager.isRegistered(.openBento) {
            failures.append("hotkeys were not unregistered")
        }
    }

    private func checkSetupAndAbout() {
        let suite = "Bento.SelfTest.Setup"
        guard let defaults = UserDefaults(suiteName: suite) else {
            failures.append("could not create setup test defaults")
            return
        }
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = SettingsStore(defaults: defaults)
        store.onVisualChange = { store.applyAppearance() }
        if store.hasCompletedSetup {
            failures.append("fresh setup state should start incomplete")
        }

        let setup = SetupWindowController(
            settings: store,
            notifications: NotificationService.shared
        )
        setup.show()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        if !setup.isVisible {
            failures.append("setup window did not open")
        }
        if let window = setup.debugWindow {
            if window.title != L10n.t("Bento Setup") {
                failures.append("unexpected setup window title: \(window.title)")
            }
            let content = window.contentView?.bounds.size ?? .zero
            if abs(content.width - SetupView.width) > 1
                || abs(content.height - SetupView.height) > 1 {
                failures.append("unexpected setup window size: \(content)")
            }
        } else {
            failures.append("setup window was not created")
        }
        store.themePreset = .ember
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        if Theme.preset != .ember {
            failures.append("setup did not pick up a live preset change")
        }
        store.themePreset = .paper
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        setup.close()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if setup.isVisible {
            failures.append("setup window did not close")
        }
        if !store.hasCompletedSetup || !SettingsStore(defaults: defaults).hasCompletedSetup {
            failures.append("closing setup did not mark setup complete")
        }

        setup.show()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if !setup.isVisible {
            failures.append("setup window did not reopen")
        }
        setup.close()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        let about = AboutWindowController(settings: store, onOpenSetup: {})
        about.show()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if !about.isVisible {
            failures.append("About window did not open")
        }
        store.themePreset = .nord
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        if Theme.preset != .nord {
            failures.append("About did not pick up a live preset change")
        }
        store.themePreset = .paper
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        about.close()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        if about.isVisible {
            failures.append("About window did not close")
        }
    }

    private func checkReset(
        _ model: AppModel,
        controller: StatusItemController,
        defaults: UserDefaults
    ) {
        let settings = model.settings
        settings.completeSetup()
        settings.appearance = .native
        settings.theme = .dark
        settings.themePreset = .nord
        settings.activeSettingsPage = .shortcuts
        settings.showPanelOnLaunch = true
        settings.setFeature(.devices, enabled: false)
        settings.setHotKey(
            HotKeyShortcut(keyCode: 11, modifiers: [.command, .option]),
            for: .openBento
        )
        LanguagePreference.apply(.russian, in: defaults)
        model.loginItem?.setEnabled(true)

        guard let swatch = BentoColor(hex: "#C24A25") else {
            failures.append("reset test color fixture is invalid")
            return
        }
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("Bento.SelfTest.ResetPasteboard"))
        defer { pasteboard.clearContents() }
        controller.chooseColor(swatch, pasteboard: pasteboard)
        model.color.pin(swatch)
        model.pomodoro.setDuration(minutes: 5)
        model.pomodoro.start()
        model.awake.setDuration(30)
        controller.showSettings()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        if model.loginItem?.isEnabled != true {
            failures.append("login item was not enabled before reset")
        }

        model.resetAll()
        controller.resetTransientState()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if settings.hasCompletedSetup {
            failures.append("reset did not return to the first-run setup state")
        }
        if settings.enabledFeatures != Set(AppFeature.allCases) {
            failures.append("reset did not re-enable all modules")
        }
        if settings.appearance != .bento || settings.theme != .system {
            failures.append("reset did not restore appearance defaults")
        }
        if settings.showPanelOnLaunch {
            failures.append("reset did not clear show panel on launch")
        }
        if settings.hotKey(for: .focus) != SettingsStore.defaultHotKeys[.focus]
            || settings.hotKey(for: .color) != SettingsStore.defaultHotKeys[.color]
            || settings.hotKey(for: .openBento) != nil {
            failures.append("reset did not restore default hotkeys")
        }
        if LanguagePreference.current(in: defaults) != .system {
            failures.append("reset did not restore the system language")
        }
        if model.color.current != nil
            || !model.color.pinned.isEmpty
            || !model.color.recents.isEmpty {
            failures.append("reset did not clear the color library")
        }
        if model.pomodoro.isRunning || abs(model.pomodoro.remaining - 25 * 60) > 0.01 {
            failures.append("reset did not stop and reset the focus timer")
        }
        if model.awake.isOn || model.awake.debugAssertionActive {
            failures.append("reset did not stop awake and release its assertion")
        }
        if model.loginItem?.isEnabled == true {
            failures.append("reset did not unregister the login item")
        }
        if controller.debugIsSettingsPane || controller.debugIsColorPane {
            failures.append("reset did not return the popover to the panel")
        }
        if settings.themePreset != .paper || Theme.preset != .paper {
            failures.append(
                "reset did not restore the Paper preset: \(settings.themePreset), \(Theme.preset)"
            )
        }
        if settings.activeSettingsPage != .overview {
            failures.append("reset did not return settings to the overview")
        }
        if controller.debugIsPopoverShown {
            failures.append("reset did not close the popover before setup")
        }

        let reloaded = SettingsStore(defaults: defaults)
        if reloaded.hasCompletedSetup {
            failures.append("reset setup state did not persist")
        }
        if reloaded.enabledFeatures != Set(AppFeature.allCases) {
            failures.append("reset modules did not persist")
        }
        if reloaded.hotKey(for: .openBento) != nil
            || reloaded.hotKey(for: .focus) != SettingsStore.defaultHotKeys[.focus]
            || reloaded.hotKey(for: .color) != SettingsStore.defaultHotKeys[.color] {
            failures.append("reset hotkeys did not persist")
        }
        if reloaded.appearance != .bento || reloaded.theme != .system {
            failures.append("reset appearance did not persist")
        }
        if reloaded.themePreset != .paper {
            failures.append("reset preset did not persist: \(reloaded.themePreset)")
        }
    }

    private func checkNotificationDecisions() {
        if NotificationService.canDeliver(.denied) {
            failures.append("denied notifications should use the fallback")
        }
        if NotificationService.canDeliver(.notDetermined) {
            failures.append("undecided notifications should not count as delivered")
        }
        if !NotificationService.canDeliver(.authorized)
            || !NotificationService.canDeliver(.provisional) {
            failures.append("allowed notifications should be delivered")
        }
    }

    private func checkNoticeSurfaces(_ model: AppModel, controller: StatusItemController) {
        if !controller.debugIsPopoverShown {
            controller.show()
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        }
        controller.showPanel()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        let baseHeight = PanelMetrics.panelHeight(for: model)
        let notice = PanelNotice(
            title: L10n.t("USB connected"),
            body: "Portable SSD",
            symbol: "cable.connector"
        )

        controller.presentNotice(notice)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if !controller.debugPanelHasNotice {
            failures.append("panel notice did not appear")
        }
        let noticeHeight = baseHeight + PanelMetrics.noticeHeight
        if abs(controller.debugPopoverSize.height - noticeHeight) > 1 {
            failures.append(
                "panel did not grow for a notice: \(controller.debugPopoverSize)"
            )
        }

        model.clearNotice()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if controller.debugPanelHasNotice {
            failures.append("panel notice did not clear")
        }
        if abs(controller.debugPopoverSize.height - baseHeight) > 1 {
            failures.append("panel did not shrink after the notice")
        }

        controller.debugClosePopover()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        controller.presentNotice(notice)
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        if !controller.debugNoticeToastIsVisible {
            failures.append("notice toast did not appear while the panel is closed")
        }
        if let frame = controller.debugNoticeToastFrame {
            if frame.width < 200 || frame.height < 40 {
                failures.append("notice toast has an invalid frame: \(frame)")
            }
        } else {
            failures.append("notice toast has no frame")
        }
        controller.debugHideNoticeToast()

        controller.showSettings()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        controller.presentNotice(notice)
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        if !controller.debugNoticeToastIsVisible {
            failures.append("notice toast did not appear over the settings pane")
        }
        if controller.debugPanelHasNotice {
            failures.append("settings pane should not show the panel notice")
        }
        controller.debugHideNoticeToast()

        controller.showPanel()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    private func checkSettingsPane(_ model: AppModel, controller: StatusItemController) {
        if !controller.debugIsPopoverShown {
            controller.show()
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        }

        guard let startContent = controller.debugPopoverContentFrame,
              let startWindow = controller.debugPopoverWindowFrame else {
            failures.append("missing popover geometry before opening settings")
            return
        }

        controller.showSettings()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if !controller.debugIsSettingsPane {
            failures.append("settings pane did not open")
        }
        if !controller.debugIsPopoverShown {
            failures.append("settings pane did not appear in the popover")
        }
        if abs(controller.debugPopoverSize.height - PanelMetrics.settingsHeight) > 1 {
            failures.append("unexpected settings pane size: \(controller.debugPopoverSize)")
        }
        if abs(PanelMetrics.settingsHeight - 368) > 0.5 {
            failures.append("settings pane should be 368 points tall")
        }
        checkPopoverGeometry(
            controller,
            contentOrigin: startContent.origin,
            topEdge: startWindow.maxY,
            context: "settings pane"
        )

        for page in SettingsPage.allCases {
            model.settings.activeSettingsPage = page
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            if !controller.debugIsSettingsPane {
                failures.append("settings pane closed on the \(page.rawValue) page")
            }
            if abs(controller.debugPopoverSize.height - PanelMetrics.settingsHeight) > 1 {
                failures.append(
                    "settings \(page.rawValue) page changed the pane size: \(controller.debugPopoverSize)"
                )
            }
        }
        model.settings.activeSettingsPage = .overview
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        // Switching the surface style, theme or preset from inside settings must
        // keep the pane and the selected page in place.
        model.settings.activeSettingsPage = .appearance
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        let previousAppearance = model.settings.appearance
        model.settings.appearance = .native
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if !controller.debugIsSettingsPane {
            failures.append("settings pane closed during a surface style switch")
        }
        if model.settings.activeSettingsPage != .appearance {
            failures.append("surface style switch reset the settings page")
        }
        if abs(controller.debugPopoverSize.height - PanelMetrics.settingsHeight) > 1 {
            failures.append("settings pane resized during a surface style switch")
        }
        checkPopoverGeometry(
            controller,
            contentOrigin: startContent.origin,
            topEdge: startWindow.maxY,
            context: "settings style switch"
        )
        model.settings.appearance = previousAppearance
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        let previousTheme = model.settings.theme
        model.settings.theme = .dark
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if !controller.debugIsSettingsPane {
            failures.append("settings pane closed during a theme switch")
        }
        if model.settings.activeSettingsPage != .appearance {
            failures.append("theme switch reset the settings page")
        }
        if NSApp.appearance?.name != .darkAqua {
            failures.append("theme switch did not force the dark appearance")
        }
        if abs(controller.debugPopoverSize.height - PanelMetrics.settingsHeight) > 1 {
            failures.append("settings pane resized during a theme switch")
        }
        checkPopoverGeometry(
            controller,
            contentOrigin: startContent.origin,
            topEdge: startWindow.maxY,
            context: "settings theme switch"
        )

        let previousPreset = model.settings.themePreset
        model.settings.themePreset = .tokyoNight
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if !controller.debugIsSettingsPane {
            failures.append("settings pane closed during a preset switch")
        }
        if model.settings.activeSettingsPage != .appearance {
            failures.append("preset switch reset the settings page")
        }
        if Theme.preset != .tokyoNight {
            failures.append("preset switch did not reach the theme layer")
        }
        if abs(controller.debugPopoverSize.height - PanelMetrics.settingsHeight) > 1 {
            failures.append("settings pane resized during a preset switch")
        }
        checkPopoverGeometry(
            controller,
            contentOrigin: startContent.origin,
            topEdge: startWindow.maxY,
            context: "settings preset switch"
        )
        model.settings.theme = previousTheme
        model.settings.themePreset = previousPreset
        model.settings.activeSettingsPage = .overview
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        controller.showPanel()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        if controller.debugIsSettingsPane {
            failures.append("settings pane did not close")
        }
        let panelHeight = PanelMetrics.panelHeight(for: model)
        if abs(controller.debugPopoverSize.height - panelHeight) > 1 {
            failures.append(
                "panel did not return to its size: \(controller.debugPopoverSize)"
            )
        }
        checkPopoverGeometry(
            controller,
            contentOrigin: startContent.origin,
            topEdge: startWindow.maxY,
            context: "panel"
        )

        // Closing the popover must reset the next presentation to the panel.
        controller.showSettings()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        controller.debugClosePopover()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        controller.show()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if controller.debugIsSettingsPane {
            failures.append("settings pane survived a popover close")
        }
        if abs(controller.debugPopoverSize.height - panelHeight) > 1 {
            failures.append("popover did not reopen on the panel")
        }
        checkPopoverGeometry(
            controller,
            contentOrigin: startContent.origin,
            topEdge: startWindow.maxY,
            context: "reopened panel"
        )
    }

    private func checkSettingsPagesFit() {
        let suiteName = "Bento.SelfTest.Layout"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            failures.append("could not create layout test defaults")
            return
        }
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let probe = SettingsStore(defaults: defaults)
        probe.appearance = .bento
        probe.themePreset = .paper
        Theme.style = .bento
        Theme.preset = .paper

        let contentWidth = SettingsLayout.contentWidth
        // The pane reserves one point below the content for the scroll fallback.
        let maxHeight = SettingsLayout.contentHeight - 1
        var measurements: [(String, CGFloat)] = []
        var fitFailed = false

        func fittedHeight(
            page: SettingsPage,
            loginItem: LoginItemModel,
            updater: UpdaterSettingsModel,
            notifications: NotificationService
        ) -> CGFloat {
            probe.activeSettingsPage = page
            let view = SettingsView(
                settings: probe,
                loginItem: loginItem,
                updater: updater,
                notifications: notifications,
                onOpenSetup: {},
                onResetBento: {}
            )
            .frame(width: contentWidth, alignment: .topLeading)
            let hosting = NSHostingView(rootView: view)
            hosting.frame = NSRect(x: 0, y: 0, width: contentWidth, height: 1200)
            let window = NSWindow(
                contentRect: hosting.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.appearance = NSAppearance(named: .aqua)
            window.contentView = hosting
            window.isReleasedWhenClosed = false
            window.setFrameOrigin(NSPoint(x: -4000, y: -4000))
            hosting.layoutSubtreeIfNeeded()
            let height = ceil(hosting.fittingSize.height)
            window.orderOut(nil)
            window.contentView = nil
            return height
        }

        func check(
            _ context: String,
            page: SettingsPage,
            loginItem: LoginItemModel? = nil,
            updater: UpdaterSettingsModel? = nil,
            notifications: NotificationService? = nil,
            scrolls: Bool = false
        ) {
            let height = fittedHeight(
                page: page,
                loginItem: loginItem ?? LoginItemModel(
                    controller: PreviewLoginItemController()
                ),
                updater: updater ?? UpdaterSettingsModel(
                    updater: PreviewUpdaterController()
                ),
                notifications: notifications ?? NotificationService(
                    authorizationStatus: .authorized
                )
            )
            measurements.append((context, height))
            if scrolls {
                if height <= SettingsLayout.contentHeight {
                    fitFailed = true
                    failures.append(
                        "\(context) settings page is expected to scroll, but fits \(Int(height)) pt"
                    )
                }
            } else if height > maxHeight {
                fitFailed = true
                failures.append(
                    "\(context) settings page needs \(Int(height)) pt, limit \(Int(maxHeight)) pt"
                )
            }
        }

        for page in SettingsPage.allCases {
            check(
                page.rawValue,
                page: page,
                scrolls: page == .focusBreaks
            )
        }

        // Native style replaces the theme/presets sections with glass darkening.
        probe.appearance = .native
        check("native appearance", page: .appearance)
        probe.appearance = .bento

        // Conditional hints: login approval, login error, denied notifications,
        // disabled modules and shortcut registration failure.
        check(
            "system approval + denied notifications",
            page: .system,
            loginItem: LoginItemModel(
                controller: PreviewLoginItemController(status: .requiresApproval)
            ),
            notifications: NotificationService(authorizationStatus: .denied)
        )
        check(
            "system denied notifications",
            page: .system,
            notifications: NotificationService(authorizationStatus: .denied)
        )

        let failing = LoginItemModel(
            controller: PreviewLoginItemController(
                status: .notRegistered,
                registerError: NSError(
                    domain: "Bento.SelfTest",
                    code: 1,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "The operation could not be completed because the login item is not available in System Settings."
                    ]
                )
            )
        )
        failing.setEnabled(true)
        if failing.lastError == nil {
            failures.append("login item error fixture did not produce a message")
        }
        check("system login error", page: .system, loginItem: failing)

        probe.setFeature(.color, enabled: false)
        probe.setHotKeyRegistrationFailures([.focus, .color])
        check("shortcuts with disabled module + registration failure", page: .shortcuts)
        check("modules with one disabled", page: .modules)
        probe.setFeature(.color, enabled: true)
        probe.setHotKeyRegistrationFailures([])
        probe.appearance = .bento
        probe.themePreset = .paper

        if fitFailed
            || ProcessInfo.processInfo.environment["BENTO_FIT_VERBOSE"] != nil
        {
            for (context, height) in measurements {
                print("fit \(context): \(Int(height)) pt (limit \(Int(maxHeight)) pt)")
            }
        }
    }

    private func checkColorPane(
        _ model: AppModel,
        controller: StatusItemController,
        defaults: UserDefaults
    ) {
        if !controller.debugIsPopoverShown {
            controller.show()
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        }

        guard let startContent = controller.debugPopoverContentFrame,
              let startWindow = controller.debugPopoverWindowFrame else {
            failures.append("missing popover geometry before opening the color pane")
            return
        }

        guard let swatch = BentoColor(hex: "#C24A25") else {
            failures.append("color test fixture is invalid")
            return
        }

        let pasteboard = NSPasteboard(name: NSPasteboard.Name("Bento.SelfTest.Pasteboard"))
        defer { pasteboard.clearContents() }
        controller.chooseColor(swatch, pasteboard: pasteboard)
        if model.color.current != swatch || model.color.recents.first?.color != swatch {
            failures.append("choosing a color did not update the selection and history")
        }
        if pasteboard.string(forType: .string) != "#C24A25" {
            failures.append("choosing a color did not copy its HEX")
        }

        let copyExamples: [(ColorCopyFormat, String)] = [
            (.hex, "#C24A25"),
            (.rgb, "rgb(194, 74, 37)"),
            (.hsl, "hsl(14, 68%, 45%)"),
            (.swiftUI, "Color(.sRGB, red: 0.7608, green: 0.2902, blue: 0.1451, opacity: 1)"),
            (.nsColor, "NSColor(srgbRed: 0.7608, green: 0.2902, blue: 0.1451, alpha: 1)")
        ]
        for (format, expected) in copyExamples {
            controller.copyCurrentColor(as: format, pasteboard: pasteboard)
            if pasteboard.string(forType: .string) != expected {
                failures.append("\(format.rawValue) did not reach the pasteboard")
            }
        }

        guard let recent = model.color.recents.first else { return }
        model.color.pin(swatch)
        model.color.rename(id: recent.id, to: "Persimmon")
        let reloaded = ColorModel(defaults: defaults)
        if reloaded.current != swatch || reloaded.pinned.first?.id != recent.id
            || reloaded.pinned.first?.name != "Persimmon" || !reloaded.recents.isEmpty {
            failures.append("the current color and named pin did not persist")
        }

        for tab in ColorPaneTab.allCases {
            controller.showColorPane(tab: tab)
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            if !controller.debugIsPopoverShown || controller.debugColorTab != tab {
                failures.append("the \(tab.rawValue) color tab did not open")
            }
            let size = controller.debugPopoverSize
            let contentSize = controller.debugPopoverContentFrame?.size ?? .zero
            let expectedWidth: CGFloat = 312
            let expectedHeight: CGFloat = 368
            if abs(size.width - expectedWidth) > 1 || abs(size.height - expectedHeight) > 1
                || abs(contentSize.width - expectedWidth) > 1
                || abs(contentSize.height - expectedHeight) > 1 {
                failures.append("unexpected \(tab.rawValue) size: \(size), content \(contentSize)")
            }
            checkPopoverGeometry(
                controller,
                contentOrigin: startContent.origin,
                topEdge: startWindow.maxY,
                context: "\(tab.rawValue) color tab"
            )
        }
        checkPaletteExport(swatch, controller: controller)

        if BentoColor(nsColor: swatch.nsColor) != swatch {
            failures.append("NSColor conversion changed the sampled color")
        }

        controller.debugShowToast(swatch)
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        if !controller.debugToastIsVisible {
            failures.append("color toast did not appear")
        }
        if let frame = controller.debugToastFrame {
            if frame.width < 150 || frame.height < 40 {
                failures.append("color toast has an invalid frame: \(frame)")
            }
        } else {
            failures.append("color toast has no frame")
        }
        controller.debugHideToast()
        if controller.debugToastIsVisible {
            failures.append("color toast did not hide")
        }

        controller.showPanel()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        if controller.debugIsColorPane {
            failures.append("color pane did not return to the panel")
        }
        if abs(controller.debugPopoverSize.height - PanelMetrics.panelHeight(for: model)) > 1 {
            failures.append("popover did not return to the panel height")
        }
        checkPopoverGeometry(
            controller,
            contentOrigin: startContent.origin,
            topEdge: startWindow.maxY,
            context: "panel after color"
        )
    }

    private func checkPaletteExport(_ swatch: BentoColor, controller: StatusItemController) {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent("Bento-SelfTest-\(UUID())", isDirectory: true)
        do {
            try files.createDirectory(at: directory, withIntermediateDirectories: false)
            defer { try? files.removeItem(at: directory) }
            controller.showColorPane(tab: .palette)

            let css = directory.appendingPathComponent(PaletteFileFormat.css.filename)
            controller.exportPalette(as: .css, initialDirectory: directory)
            guard let panel = waitForSavePanel(controller) else { return }
            panel.cancel(nil)
            checkReturnToPalette(controller, after: "cancel")
            if files.fileExists(atPath: css.path) {
                failures.append("canceling the save dialog wrote a file")
            }

            // The system's Save button lives outside Bento's process. Give the controller
            // the selected URL without depending on system-wide input permissions in CI.
            for format in PaletteFileFormat.allCases {
                controller.exportPalette(as: format) { panel, complete in
                    if controller.debugIsPopoverShown || panel.nameFieldStringValue != format.filename {
                        self.failures.append("the \(format.rawValue) dialog was not ready to save")
                    }
                    complete(directory.appendingPathComponent(format.filename))
                }
                checkReturnToPalette(controller, after: "\(format.rawValue) save")
            }

            let cssText = try String(contentsOf: css, encoding: .utf8)
            if !cssText.contains("--color-persimmon: #C24A25;") {
                failures.append("the saved CSS is missing the named swatch")
            }

            let ase = directory.appendingPathComponent(PaletteFileFormat.ase.filename)
            let file = try Data(contentsOf: ase)
            if file.count <= 12 || !file.starts(with: "ASEF".utf8) {
                failures.append("the exported palette is not an ASE file")
            }

            let png = directory.appendingPathComponent(PaletteFileFormat.png.filename)
            guard let image = NSBitmapImageRep(data: try Data(contentsOf: png)),
                  image.pixelsWide == 1416, image.pixelsHigh == 368,
                  image.bitsPerSample == 8, image.samplesPerPixel == 3,
                  image.cgImage?.colorSpace == CGColorSpace(name: CGColorSpace.sRGB) else {
                failures.append("the PNG swatch sheet did not render at 2× in sRGB")
                return
            }
            // Read the encoded components directly, without AppKit's calibrated RGB conversion.
            var pixel = [0, 0, 0]
            image.getPixel(&pixel, atX: 148, y: 190)
            if pixel != [Int(swatch.red), Int(swatch.green), Int(swatch.blue)] {
                failures.append("the PNG swatch sheet did not preserve the pinned sRGB color")
            }
        } catch {
            failures.append("temporary palette export failed: \(error.localizedDescription)")
        }
    }

    private func waitForSavePanel(_ controller: StatusItemController) -> NSSavePanel? {
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline {
            if let panel = controller.debugPaletteSavePanel, panel.isVisible {
                if controller.debugIsPopoverShown {
                    failures.append("the transient popover stayed open during the save dialog")
                }
                return panel
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        failures.append("the palette save dialog did not open")
        return nil
    }

    private func checkReturnToPalette(_ controller: StatusItemController, after action: String) {
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline {
            if controller.debugPaletteSavePanel == nil, controller.debugIsPopoverShown,
               controller.debugColorTab == .palette { return }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        failures.append("the palette did not reopen after \(action)")
    }

    private func checkPopoverGeometry(
        _ controller: StatusItemController,
        contentOrigin: NSPoint,
        topEdge: CGFloat,
        context: String
    ) {
        if let content = controller.debugPopoverContentFrame {
            if abs(content.origin.x - contentOrigin.x) > 0.5
                || abs(content.origin.y - contentOrigin.y) > 0.5 {
                failures.append(
                    "\(context) shifted the content: \(content.origin) vs \(contentOrigin)"
                )
            }
        } else {
            failures.append("\(context) has no content view")
        }

        if let window = controller.debugPopoverWindowFrame,
           abs(window.maxY - topEdge) > 1 {
            failures.append(
                "\(context) moved the popover top edge: \(window.maxY) vs \(topEdge)"
            )
        }
    }
}
