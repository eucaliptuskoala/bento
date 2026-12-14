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
                color: ColorModel(),
                volumeProvider: { [USBVolume.mock] },
                ejector: PreviewDiskEjector()
            )
        }
        return AppModel(
            usb: .live(),
            sleepAssertion: SleepAssertion(),
            settings: SettingsStore(),
            color: ColorModel(),
            volumeProvider: { USBVolumeEnumerator.snapshot() },
            ejector: DiskArbitrationEjector()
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
        model.onUSBEvent = { [weak self] change in
            self?.handleUSBChange(change)
        }
        model.onEjectReport = { [weak self] report in
            self?.handleEjectReport(report)
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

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
            let minutes = model.pomodoro.activeBreakMinutes
            post(
                title: L10n.t("Focus complete"),
                body: model.pomodoro.currentBreakIsLong
                    ? L10n.count("notif.longBreakBody", minutes)
                    : L10n.count("notif.breakBody", minutes),
                symbol: "timer"
            )
        case .breakTime:
            post(
                title: L10n.t("Break over"),
                body: L10n.t("Ready for another focus session."),
                symbol: "cup.and.saucer"
            )
        }
        NotificationService.shared.playChime(soundName: model.settings.completionSound)
        statusController?.show()
    }

    private func handleUSBChange(_ change: USBChange) {
        let connected = change.connected.map(\.name)
        let disconnected = change.disconnected.map(\.name)

        if !connected.isEmpty && !disconnected.isEmpty {
            post(
                title: L10n.t("USB devices changed"),
                body: L10n.format(
                    "Connected: %@. Disconnected: %@.",
                    AppDelegate.summary(connected),
                    AppDelegate.summary(disconnected)
                ),
                symbol: "cable.connector"
            )
        } else if !connected.isEmpty {
            post(
                title: L10n.t("USB connected"),
                body: AppDelegate.summary(connected),
                symbol: "cable.connector"
            )
        } else if !disconnected.isEmpty {
            post(
                title: L10n.t("USB disconnected"),
                body: AppDelegate.summary(disconnected),
                symbol: "cable.connector.slash"
            )
        }
    }

    private func handleEjectReport(_ report: EjectReport) {
        guard !report.isEmpty else { return }

        var lines: [String] = []
        if !report.ejected.isEmpty {
            lines.append(L10n.format("Ejected %@", AppDelegate.summary(report.ejected)))
        }
        if !report.busy.isEmpty {
            lines.append(L10n.format(
                "%@ is still in use",
                AppDelegate.summary(report.busy)
            ))
        }
        lines.append(contentsOf: report.failed)

        let success = report.busy.isEmpty && report.failed.isEmpty
        statusController?.presentNotice(PanelNotice(
            title: success ? L10n.t("USB ejected") : L10n.t("Could not eject"),
            body: lines.joined(separator: " · "),
            symbol: success ? "eject.fill" : "exclamationmark.triangle"
        ))
    }

    private func post(title: String, body: String, symbol: String) {
        Task { [weak self] in
            let delivered = await NotificationService.shared.post(
                title: title,
                body: body
            )
            guard let self, !delivered else { return }
            self.statusController?.presentNotice(PanelNotice(
                title: title,
                body: body,
                symbol: symbol
            ))
        }
    }

    private static func summary(_ names: [String]) -> String {
        guard names.count > 1 else { return names.first ?? "" }
        if names.count == 2 {
            return L10n.format("namePair", names[0], names[1])
        }
        return L10n.format(
            "nameListMore",
            names[0],
            names[1],
            names.count - 2
        )
    }

    @objc private func handleWake() {
        // The USB tree can flap while the Mac wakes; do not report that burst.
        model.usb.suppressChanges(for: 8)
        NotificationService.shared.refreshAuthorizationStatus()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        // The user may have approved Bento in System Settings while the app
        // was inactive; pick up the new SMAppService and notification status.
        loginItemModel?.refresh()
        NotificationService.shared.refreshAuthorizationStatus()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusController?.show()
        return false
    }
}
