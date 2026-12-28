import AppKit
import BentoCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppDelegate.makeModel()
    private var statusController: StatusItemController?
    private var setupController: SetupWindowController?
    private var aboutController: AboutWindowController?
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
        setupController = SetupWindowController(settings: model.settings)
        aboutController = AboutWindowController(settings: model.settings) { [weak self] in
            self?.showSetup()
        }

        statusController?.onOpenSetup = { [weak self] in
            self?.showSetup()
        }
        statusController?.onOpenAbout = { [weak self] in
            self?.aboutController?.show()
        }
        statusController?.onResetBento = { [weak self] in
            self?.confirmResetBento()
        }

        model.onPhaseFinished = { [weak self] phase in
            self?.handlePhaseFinished(phase)
        }
        model.onUSBEvent = { [weak self] change in
            self?.handleUSBChange(change)
        }
        model.onEjectReport = { [weak self] report in
            self?.handleEjectReport(report)
        }

        // AppModel owns onFeaturesChange for applying module state; append the
        // shortcut registration pass so disabled modules lose their hotkeys.
        let previousFeaturesChange = model.settings.onFeaturesChange
        model.settings.onFeaturesChange = { [weak self] in
            previousFeaturesChange?()
            self?.registerHotKeys()
        }
        model.settings.onHotKeysChange = { [weak self] in
            self?.registerHotKeys()
        }
        model.settings.onRecordingStateChange = { [weak self] in
            self?.registerHotKeys()
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        hotKeyManager = HotKeyManager()
        registerHotKeys()

        if !model.settings.hasCompletedSetup {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.showSetup()
            }
        }

        if ProcessInfo.processInfo.environment["BENTO_SHOW_PANEL_ON_LAUNCH"] == "1"
            || CommandLine.arguments.contains("--show-panel")
            || model.settings.showPanelOnLaunch {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.statusController?.show()
            }
        }
    }

    // MARK: - Hotkeys

    private func registerHotKeys() {
        guard let hotKeyManager else { return }
        let settings = model.settings

        // While the settings UI records a shortcut, release all global
        // bindings so even Bento's own combinations reach the recorder.
        guard !settings.isRecordingHotKey else {
            _ = hotKeyManager.update(bindings: [])
            settings.setHotKeyRegistrationFailures([])
            return
        }

        let bindings = HotKeyAction.allCases.compactMap { action -> HotKeyManager.Binding? in
            guard action.isAvailable(in: settings.enabledFeatures),
                  let shortcut = settings.hotKey(for: action) else {
                return nil
            }
            let handler: @MainActor () -> Void
            switch action {
            case .focus:
                handler = { [weak self] in
                    guard let self,
                          !self.model.settings.isRecordingHotKey,
                          self.model.settings.isFeatureEnabled(.focus) else { return }
                    self.model.pomodoro.toggle()
                }
            case .color:
                handler = { [weak self] in
                    guard let self,
                          !self.model.settings.isRecordingHotKey,
                          self.model.settings.isFeatureEnabled(.color) else { return }
                    self.statusController?.pickColorFromHotKey()
                }
            case .openBento:
                handler = { [weak self] in
                    guard let self, !self.model.settings.isRecordingHotKey else { return }
                    self.statusController?.togglePanelFromHotKey()
                }
            }
            return HotKeyManager.Binding(
                action: action,
                keyCode: shortcut.keyCode,
                modifiers: shortcut.modifiers.rawValue,
                handler: handler
            )
        }
        let failures = hotKeyManager.update(bindings: bindings)
        settings.setHotKeyRegistrationFailures(Set(failures.keys))
    }

    // MARK: - Setup and reset

    private func showSetup() {
        statusController?.closePopover()
        setupController?.show()
    }

    private func confirmResetBento() {
        let alert = NSAlert()
        alert.messageText = L10n.t("Reset Bento?")
        alert.informativeText = L10n.t("This clears settings, the color library and shortcuts, turns off launch at login and stops timers. This cannot be undone.")
        alert.alertStyle = .warning
        alert.addButton(withTitle: L10n.t("Reset"))
        alert.addButton(withTitle: L10n.t("Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            resetBento()
        }
    }

    private func resetBento() {
        statusController?.closePopover()
        aboutController?.close()
        model.resetAll()
        statusController?.resetTransientState()
        showSetup()
    }

    // MARK: - Notifications and events

    private func handlePhaseFinished(_ phase: PomodoroEngine.Phase) {
        guard model.settings.isFeatureEnabled(.focus) else { return }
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
        guard model.settings.isFeatureEnabled(.devices) else { return }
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
        guard model.settings.isFeatureEnabled(.devices), !report.isEmpty else { return }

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
