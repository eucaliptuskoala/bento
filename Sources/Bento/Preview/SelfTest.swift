import AppKit
import BentoCore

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
            color: ColorModel(defaults: defaults)
        )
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
            failures.append("popover did not open")
        }
        print("debug: appActive=\(NSApp.isActive) buttonWindow=\(controller.debugButtonWindow != nil) windowVisible=\(controller.debugButtonWindow?.isVisible ?? false) popover=\(controller.debugIsPopoverShown)")

        checkSettings(settings, defaults: testDefaults)
        checkPanelAppearance(settings, controller: controller)
        checkPanelSizing(model, controller: controller)
        checkDurationRange(model)
        checkTimer(model, controller: controller)
        checkAwake(model)
        checkPhaseFinish(model)
        checkSettingsPane(model, controller: controller)
        checkColorPane(model, controller: controller, defaults: testDefaults)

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

        settings.appearance = .dark
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        controller.show()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if !controller.debugIsPopoverShown {
            failures.append("panel did not reopen after switching to dark")
        }
        if controller.debugPanelAppearanceName != .darkAqua {
            failures.append("panel did not switch to dark appearance")
        }
        if NSApp.appearance?.name != .darkAqua {
            failures.append("dark appearance was not applied")
        }

        // Switch while the popover is open: the hosting view must re-theme in place.
        settings.appearance = .light
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if controller.debugPanelAppearanceName != .aqua {
            failures.append("panel did not switch to light while open")
        }
        if NSApp.appearance?.name != .aqua {
            failures.append("light appearance was not applied")
        }
        if !controller.debugIsPopoverShown {
            failures.append("panel closed during a live appearance switch")
        }

        controller.debugClosePopover()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        settings.appearance = .native
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        controller.show()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if Theme.style != .native {
            failures.append("macOS appearance did not switch the theme style")
        }
        if NSApp.appearance != nil {
            failures.append("macOS appearance did not follow the system")
        }
        if !controller.debugIsPopoverShown {
            failures.append("panel did not reopen in macOS appearance")
        }

        controller.debugClosePopover()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        settings.appearance = .system
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        controller.show()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if NSApp.appearance != nil {
            failures.append("system appearance was not restored")
        }
        if Theme.style != .bento {
            failures.append("system appearance did not restore the bento theme")
        }
        if !controller.debugIsPopoverShown {
            failures.append("panel did not reopen after restoring system appearance")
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
        checkPopoverGeometry(
            controller,
            contentOrigin: startContent.origin,
            topEdge: startWindow.maxY,
            context: "settings pane"
        )

        // Switching the theme from inside settings must keep the pane in place.
        let previousAppearance = model.settings.appearance
        model.settings.appearance = .native
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        if !controller.debugIsSettingsPane {
            failures.append("settings pane closed during a theme switch")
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
        model.settings.appearance = previousAppearance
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

        controller.debugShowColorPane()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))

        if !controller.debugIsColorPane {
            failures.append("color pane did not open")
        }
        if !controller.debugIsPopoverShown {
            failures.append("color pane did not appear in the popover")
        }
        if abs(controller.debugPopoverSize.height - PanelMetrics.colorHeight) > 1 {
            failures.append("unexpected color pane size: \(controller.debugPopoverSize)")
        }
        checkPopoverGeometry(
            controller,
            contentOrigin: startContent.origin,
            topEdge: startWindow.maxY,
            context: "color pane"
        )

        guard let swatch = BentoColor(hex: "#C24A25") else {
            failures.append("color test fixture is invalid")
            return
        }

        model.color.select(swatch)
        if model.color.current != swatch {
            failures.append("color pane did not select the sample")
        }
        if model.color.recents.first != swatch {
            failures.append("color history did not receive the sample")
        }

        let reloaded = ColorModel(defaults: defaults)
        if reloaded.recents.first != swatch {
            failures.append("color history did not persist")
        }

        let pasteboard = NSPasteboard(name: NSPasteboard.Name("Bento.SelfTest.Pasteboard"))
        pasteboard.clearContents()
        controller.copyToPasteboard(swatch.hex, pasteboard: pasteboard)
        if pasteboard.string(forType: .string) != swatch.hex {
            failures.append("color hex was not copied to the pasteboard")
        }
        pasteboard.clearContents()

        let nsColor = NSColor(
            srgbRed: CGFloat(swatch.red) / 255.0,
            green: CGFloat(swatch.green) / 255.0,
            blue: CGFloat(swatch.blue) / 255.0,
            alpha: 1
        )
        if BentoColor(nsColor: nsColor) != swatch {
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
