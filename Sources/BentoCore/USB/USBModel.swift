import Foundation
import Observation

@MainActor
@Observable
public final class USBModel {
    public var devices: [USBDevice]
    public var onDevicesChange: (@MainActor () -> Void)?

    private let snapshotProvider: (@MainActor () -> [USBDevice])?
    private var pollTask: Task<Void, Never>?

    public init(
        devices: [USBDevice],
        snapshot: (@MainActor () -> [USBDevice])? = nil
    ) {
        self.devices = devices
        self.snapshotProvider = snapshot
    }

    public var totalCount: Int {
        count(in: devices)
    }

    public var hubCount: Int {
        hubs(in: devices)
    }

    public var summary: String {
        guard totalCount > 0 else { return "none" }
        let deviceWord = totalCount == 1 ? "device" : "devices"
        guard hubCount > 0 else { return "\(totalCount) \(deviceWord)" }
        let hubWord = hubCount == 1 ? "hub" : "hubs"
        return "\(totalCount) \(deviceWord) · \(hubCount) \(hubWord)"
    }

    public func refresh() {
        guard let snapshotProvider else { return }
        let snapshot = snapshotProvider()
        guard snapshot != devices else { return }
        devices = snapshot
        onDevicesChange?()
    }

    public func startPolling() {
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
