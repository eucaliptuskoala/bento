import AppKit

@MainActor
final class SelfTestDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var controller: StatusItemController?
    private var failures: [String] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = AppModel()
        self.model = model

        let controller = StatusItemController(model: model)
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
        guard let model, let controller else {
            print("SELF-TEST FAILED")
            print(" - test state missing")
            exit(1)
        }

        if !controller.debugIsPopoverShown {
            failures.append("popover did not open")
        }
        print("debug: appActive=\(NSApp.isActive) buttonWindow=\(controller.debugButtonWindow != nil) windowVisible=\(controller.debugButtonWindow?.isVisible ?? false) popover=\(controller.debugIsPopoverShown)")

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

        let hotKey = HotKeyManager {}
        if !hotKey.isRegistered {
            failures.append("hotkey could not be registered")
        }
        _ = hotKey

        let pill = StatusPill.image(
            text: model.pomodoro.timeText,
            dimmed: false,
            appearance: NSAppearance(named: .aqua) ?? NSApp.effectiveAppearance
        )
        if pill.size.width < 30 || pill.size.height < 10 {
            failures.append("status pill has invalid size")
        }

        if NSSound(named: NSSound.Name("Glass")) == nil {
            failures.append("chime sound is not available")
        }

        if failures.isEmpty {
            print("SELF-TEST OK")
            print("popover: shown")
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
}
