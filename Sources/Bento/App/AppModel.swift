import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    let pomodoro = PomodoroEngine()
    let awake = AwakeModel()
    let usb: USBModel
    var expandedDeviceIDs: Set<String> = []
    var onPhaseFinished: (@MainActor (PomodoroEngine.Phase) -> Void)?

    init(usb: USBModel? = nil) {
        self.usb = usb ?? .live()
        pomodoro.onSessionStateChange = { [weak self] in
            guard let self else { return }
            self.awake.setFocusActive(self.pomodoro.phase == .focus && self.pomodoro.isRunning)
        }
        pomodoro.onPhaseFinished = { [weak self] phase in
            self?.onPhaseFinished?(phase)
        }
    }

    func isExpanded(_ id: String) -> Bool {
        expandedDeviceIDs.contains(id)
    }

    func toggleExpansion(_ id: String) {
        if expandedDeviceIDs.contains(id) {
            expandedDeviceIDs.remove(id)
        } else {
            expandedDeviceIDs.insert(id)
        }
    }
}

enum PreviewMode {
    case idle
    case running
    case empty
}

extension AppModel {
    static func preview(_ mode: PreviewMode) -> AppModel {
        let usb = mode == .empty
            ? USBModel(devices: [])
            : USBModel(devices: USBDevice.mock)
        let model = AppModel(usb: usb)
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
