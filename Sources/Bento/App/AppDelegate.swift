import AppKit
import BentoCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppDelegate.makeModel()
    private var statusController: StatusItemController?
    private var sparkleUpdater: SparkleUpdaterController?
    private var loginItemModel: LoginItemModel?
    private var hotKeyManager: HotKeyManager?

    private static func makeUpdaterController() -> SparkleUpdaterController? {
        guard Bundle.main.bundleURL.pathExtension == "app",
              Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil,
              Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil else {
            return nil
        }
        return SparkleUpdaterController()
    }

    private static func makeModel() -> AppModel {
        if ProcessInfo.processInfo.environment["BENTO_DEMO_USB"] == "1" {
            return AppModel(
                usb: USBModel(devices: USBDevice.mock),
                sleepAssertion: SleepAssertion(),
                settings: SettingsStore(),
                color: ColorModel()
            )
        }
        return AppModel(
            usb: .live(),
            sleepAssertion: SleepAssertion(),
            settings: SettingsStore(),
            color: ColorModel()
        )
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.settings.applyAppearance()
        NotificationService.shared.prepare()

        if let updater = Self.makeUpdaterController() {
            sparkleUpdater = updater
            model.updater = UpdaterSettingsModel(updater: updater)
        }

        if Bundle.main.bundleURL.pathExtension == "app" {
            let loginItem = LoginItemModel(controller: SMAppServiceLoginItem())
            loginItemModel = loginItem
            model.loginItem = loginItem
        }

        statusController = StatusItemController(model: model)

        model.onPhaseFinished = { [weak self] phase in
            self?.handlePhaseFinished(phase)
        }

        hotKeyManager = HotKeyManager(bindings: HotKeyManager.standardBindings(
            toggleFocus: { [weak self] in
                self?.model.pomodoro.toggle()
            },
            pickColor: { [weak self] in
                self?.statusController?.pickColorFromHotKey()
            }
        ))

        if ProcessInfo.processInfo.environment["BENTO_SHOW_PANEL_ON_LAUNCH"] == "1"
            || CommandLine.arguments.contains("--show-panel")
            || model.settings.showPanelOnLaunch {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.statusController?.show()
            }
        }
    }

    private func handlePhaseFinished(_ phase: PomodoroEngine.Phase) {
        switch phase {
        case .focus:
            NotificationService.shared.post(
                title: "Focus complete",
                body: "Your \(model.pomodoro.breakMinutes) minute break has started."
            )
        case .breakTime:
            NotificationService.shared.post(
                title: "Break over",
                body: "Ready for another focus session."
            )
        }
        NotificationService.shared.playChime(soundName: model.settings.completionSound)
        statusController?.show()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        // The user may have approved Bento in System Settings while the app
        // was inactive; pick up the new SMAppService status.
        loginItemModel?.refresh()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusController?.show()
        return false
    }
}
