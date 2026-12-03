import Foundation
import Observation

@MainActor
@Observable
final class USBModel {
    var devices: [USBDevice]
    var onDevicesChange: (@MainActor () -> Void)?

    private var pollTask: Task<Void, Never>?

    init(devices: [USBDevice]) {
        self.devices = devices
    }

    static func live() -> USBModel {
        let model = USBModel(devices: USBEnumerator.snapshot())
        model.startPolling()
        return model
    }

    var totalCount: Int {
        count(in: devices)
    }

    var hubCount: Int {
        hubs(in: devices)
    }

    var summary: String {
        guard totalCount > 0 else { return "none" }
        let deviceWord = totalCount == 1 ? "device" : "devices"
        guard hubCount > 0 else { return "\(totalCount) \(deviceWord)" }
        let hubWord = hubCount == 1 ? "hub" : "hubs"
        return "\(totalCount) \(deviceWord) · \(hubCount) \(hubWord)"
    }

    func refresh() {
        let snapshot = USBEnumerator.snapshot()
        guard snapshot != devices else { return }
        devices = snapshot
        onDevicesChange?()
    }

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard let self, !Task.isCancelled else { return }
                self.refresh()
            }
        }
    }

    private func count(in list: [USBDevice]) -> Int {
        list.reduce(0) { partial, device in
            partial + 1 + count(in: device.children)
        }
    }

    private func hubs(in list: [USBDevice]) -> Int {
        list.reduce(0) { partial, device in
            partial + (device.isHub ? 1 : 0) + hubs(in: device.children)
        }
    }
}
