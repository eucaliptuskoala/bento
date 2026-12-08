import Foundation

/// A mounted volume that belongs to a USB device.
public struct USBVolume: Identifiable, Equatable {
    public let id: String
    public let name: String
    /// BSD name of the whole physical disk, e.g. `disk4` for `disk4s1`.
    public let wholeDiskBSDName: String
    /// IO-registry path of the storage device, used to find its USB ancestor.
    public let devicePath: String

    public init(
        id: String,
        name: String,
        wholeDiskBSDName: String,
        devicePath: String
    ) {
        self.id = id
        self.name = name
        self.wholeDiskBSDName = wholeDiskBSDName
        self.devicePath = devicePath
    }
}

extension USBVolume {
    public static let mock = USBVolume(
        id: "/Volumes/PortableSSD",
        name: "Portable SSD",
        wholeDiskBSDName: "disk9",
        devicePath: USBDevice.mockSSDRegistryPath
            + "/IOUSBMassStorageDriver/IOMedia@1"
    )
}

public enum USBVolumeMatcher {
    /// Maps each volume to the deepest USB device whose registry path is an
    /// ancestor of the volume's storage path.
    public static func matches(
        devices: [USBDevice],
        volumes: [USBVolume]
    ) -> [String: [USBVolume]] {
        let nodes = deviceNodes(devices)
        var result: [String: [USBVolume]] = [:]
        for volume in volumes {
            guard let deviceID = deviceID(for: volume, nodes: nodes) else { continue }
            result[deviceID, default: []].append(volume)
        }
        return result
    }

    public static func deviceID(
        for volume: USBVolume,
        in devices: [USBDevice]
    ) -> String? {
        deviceID(for: volume, nodes: deviceNodes(devices))
    }

    public static func volumes(
        for deviceID: String,
        devices: [USBDevice],
        volumes: [USBVolume]
    ) -> [USBVolume] {
        matches(devices: devices, volumes: volumes)[deviceID] ?? []
    }

    private struct Node {
        let deviceID: String
        let path: String
    }

    private static func deviceNodes(_ devices: [USBDevice]) -> [Node] {
        var nodes: [Node] = []

        func walk(_ list: [USBDevice]) {
            for device in list {
                if let path = device.registryPath, !path.isEmpty {
                    nodes.append(Node(
                        deviceID: device.id,
                        path: normalized(path)
                    ))
                }
                walk(device.children)
            }
        }

        walk(devices)
        return nodes.sorted { $0.path.count > $1.path.count }
    }

    private static func deviceID(
        for volume: USBVolume,
        nodes: [Node]
    ) -> String? {
        let volumePath = normalized(volume.devicePath)
        for node in nodes {
            if volumePath == node.path || volumePath.hasPrefix(node.path + "/") {
                return node.deviceID
            }
        }
        return nil
    }

    private static func normalized(_ path: String) -> String {
        var result = path
        while result.count > 1, result.hasSuffix("/") {
            result.removeLast()
        }
        return result
    }
}

/// Keeps Bento from offering to eject the disk it is running from, the user's
/// home volume or the boot volume.
public enum USBVolumeSafety {
    public static func isProtected(
        volumePath: String,
        protectedPaths: [String]
    ) -> Bool {
        let volume = normalized(volumePath)
        if volume == "/" { return true }

        for path in protectedPaths {
            let protected = normalized(path)
            if protected == volume || protected.hasPrefix(volume + "/") {
                return true
            }
        }
        return false
    }

    private static func normalized(_ path: String) -> String {
        var result = path
        while result.count > 1, result.hasSuffix("/") {
            result.removeLast()
        }
        return result
    }
}

public enum EjectOutcome: Equatable {
    case ejected
    case busy
    case failed(String)
}

@MainActor
public protocol DiskEjecting: AnyObject {
    func eject(wholeDiskBSDName: String) async -> EjectOutcome
}

/// Used by previews, tests and non-bundled runs where ejection is unavailable.
@MainActor
public final class NoopDiskEjector: DiskEjecting {
    public init() {}

    public func eject(wholeDiskBSDName: String) async -> EjectOutcome {
        .failed("Eject is unavailable")
    }
}

public struct EjectReport: Equatable {
    public var ejected: [String]
    public var busy: [String]
    public var failed: [String]

    public init(
        ejected: [String] = [],
        busy: [String] = [],
        failed: [String] = []
    ) {
        self.ejected = ejected
        self.busy = busy
        self.failed = failed
    }

    public var isEmpty: Bool {
        ejected.isEmpty && busy.isEmpty && failed.isEmpty
    }

    public var isSuccess: Bool {
        !ejected.isEmpty && busy.isEmpty && failed.isEmpty
    }
}
