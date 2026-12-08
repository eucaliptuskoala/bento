import Foundation
import Observation

public struct USBChange: Equatable {
    /// Top-level devices that appeared in this change. A newly connected hub is
    /// reported once, without its children.
    public let connected: [USBDevice]
    /// Top-level devices that disappeared in this change.
    public let disconnected: [USBDevice]

    public init(connected: [USBDevice], disconnected: [USBDevice]) {
        self.connected = connected
        self.disconnected = disconnected
    }

    public var isEmpty: Bool {
        connected.isEmpty && disconnected.isEmpty
    }

    static func between(old: [USBDevice], new: [USBDevice]) -> USBChange {
        let oldParents = parentMap(old)
        let newParents = parentMap(new)
        let oldIDs = Set(oldParents.keys)
        let newIDs = Set(newParents.keys)

        let addedIDs = newIDs.subtracting(oldIDs)
        let removedIDs = oldIDs.subtracting(newIDs)

        return USBChange(
            connected: topLevel(
                ids: addedIDs,
                devices: new,
                parents: newParents
            ),
            disconnected: topLevel(
                ids: removedIDs,
                devices: old,
                parents: oldParents
            )
        )
    }

    private static func parentMap(
        _ devices: [USBDevice]
    ) -> [String: String?] {
        var result: [String: String?] = [:]

        func walk(_ list: [USBDevice], parent: String?) {
            for device in list {
                result[device.id] = parent
                walk(device.children, parent: device.id)
            }
        }

        walk(devices, parent: nil)
        return result
    }

    private static func topLevel(
        ids: Set<String>,
        devices: [USBDevice],
        parents: [String: String?]
    ) -> [USBDevice] {
        let byID = dictionary(devices)
        return ids.compactMap { id in
            guard let parentEntry = parents[id] else { return nil }
            if let parent = parentEntry, ids.contains(parent) {
                return nil
            }
            return byID[id]
        }
        .sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    private static func dictionary(
        _ devices: [USBDevice]
    ) -> [String: USBDevice] {
        var result: [String: USBDevice] = [:]

        func walk(_ list: [USBDevice]) {
            for device in list {
                result[device.id] = device
                walk(device.children)
            }
        }

        walk(devices)
        return result
    }
}

@MainActor
@Observable
public final class USBModel {
    public var devices: [USBDevice]
    public var onDevicesChange: (@MainActor () -> Void)?
    public var onUSBChange: (@MainActor (USBChange) -> Void)?

    private let snapshotProvider: (@MainActor () -> [USBDevice])?
    private var pollTask: Task<Void, Never>?
    public var suppressChangesUntil: Date?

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
        let change = USBChange.between(old: devices, new: snapshot)
        devices = snapshot
        if !change.isEmpty, !isChangeSuppressed {
            onUSBChange?(change)
        }
        onDevicesChange?()
    }

    /// Hides connect/disconnect notifications while the Mac wakes or right
    /// after Bento ejects a disk itself.
    public func suppressChanges(for seconds: TimeInterval) {
        suppressChangesUntil = Date().addingTimeInterval(seconds)
    }

    private var isChangeSuppressed: Bool {
        guard let suppressChangesUntil else { return false }
        return suppressChangesUntil > Date()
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
