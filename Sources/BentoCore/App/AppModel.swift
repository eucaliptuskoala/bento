import Foundation
import Observation

@MainActor
@Observable
public final class AppModel {
    public let pomodoro = PomodoroEngine()
    public let awake: AwakeModel
    public let usb: USBModel
    public let settings: SettingsStore
    public let color: ColorModel
    public var loginItem: LoginItemModel?
    public var updater: UpdaterSettingsModel?
    public var expandedDeviceIDs: Set<String> = []
    public var onPhaseFinished: (@MainActor (PomodoroEngine.Phase) -> Void)?
    public var onLayoutChange: (@MainActor () -> Void)?

    public init(
        usb: USBModel,
        sleepAssertion: any SleepAsserting,
        settings: SettingsStore,
        color: ColorModel
    ) {
        self.usb = usb
        self.settings = settings
        self.color = color
        self.awake = AwakeModel(assertion: sleepAssertion)

        pomodoro.onSessionStateChange = { [weak self] in
            guard let self else { return }
            self.awake.setFocusActive(self.pomodoro.phase == .focus && self.pomodoro.isRunning)
        }
        pomodoro.onPhaseFinished = { [weak self] phase in
            self?.onPhaseFinished?(phase)
        }
        self.usb.onDevicesChange = { [weak self] in
            self?.onLayoutChange?()
        }
    }

    public func isExpanded(_ id: String) -> Bool {
        expandedDeviceIDs.contains(id)
    }

    public func toggleExpansion(_ id: String) {
        if expandedDeviceIDs.contains(id) {
            expandedDeviceIDs.remove(id)
        } else {
            expandedDeviceIDs.insert(id)
        }
        onLayoutChange?()
    }
}

public enum PreviewMode {
    case idle
    case running
    case empty
}

extension AppModel {
    public static func preview(_ mode: PreviewMode) -> AppModel {
        let usb = mode == .empty
            ? USBModel(devices: [])
            : USBModel(devices: USBDevice.mock)
        let defaults = UserDefaults(suiteName: "Bento.PreviewDefaults") ?? .standard
        let color = ColorModel(defaults: defaults)
        color.clearHistory()
        for hex in ["#7C766B", "#4F6F4A", "#3E6F8E", "#E8C67A", "#1D1B18", "#C24A25"] {
            if let value = BentoColor(hex: hex) {
                color.select(value)
            }
        }
        let model = AppModel(
            usb: usb,
            sleepAssertion: NoopSleepAssertion(),
            settings: SettingsStore(defaults: defaults),
            color: color
        )
        model.awake.setDuration(30)
        model.awake.remaining = 18 * 60
        model.expandedDeviceIDs = ["hub"]

        if mode == .running {
            model.pomodoro.remaining = 18 * 60 + 42
            model.pomodoro.isRunning = true
            model.pomodoro.cyclesCompleted = 2
        }

        return model
    }
}
