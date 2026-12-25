import AppKit
import BentoCore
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
        checkColorPane(model, controller: controller, defaults: testDefaults)
        checkNoticeSurfaces(model, controller: controller)

        let hotKeys = HotKeyManager(bindings: HotKeyManager.standardBindings(
            toggleFocus: {},
            pickColor: {}
        ))
        if !hotKeys.isRegistered(id: 1) {
            failures.append("focus hotkey could not be registered")
        }
        if !hotKeys.isRegistered(id: 2) {
            failures.append("color hotkey could not be registered")
        }
        _ = hotKeys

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
        if settings.activeSettingsTab != .system {
            failures.append("settings should open on the system tab")
        }

        settings.activeSettingsTab = .focusTimer
        let reloadedTab = SettingsStore(defaults: defaults)
        if reloadedTab.activeSettingsTab != .system {
            failures.append("settings tab should not persist")
        }
        settings.activeSettingsTab = .system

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

        // Switching the surface style or theme from inside settings must keep
        // the pane and its selected tab in place.
        model.settings.activeSettingsTab = .appearance
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        let previousAppearance = model.settings.appearance
        model.settings.appearance = .native
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if !controller.debugIsSettingsPane {
            failures.append("settings pane closed during a surface style switch")
        }
        if model.settings.activeSettingsTab != .appearance {
            failures.append("surface style switch reset the settings tab")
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
        if model.settings.activeSettingsTab != .appearance {
            failures.append("theme switch reset the settings tab")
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
        model.settings.theme = previousTheme
        model.settings.activeSettingsTab = .system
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
