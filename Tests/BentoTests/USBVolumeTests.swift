import XCTest
@testable import BentoCore

@MainActor
final class USBVolumeTests: XCTestCase {
    private func device(
        _ id: String,
        path: String? = nil,
        children: [USBDevice] = []
    ) -> USBDevice {
        USBDevice(
            id: id,
            name: id,
            subtitle: "Storage",
            symbol: "externaldrive",
            children: children,
            registryPath: path
        )
    }

    private func volume(
        _ name: String,
        path: String,
        disk: String = "disk9"
    ) -> USBVolume {
        USBVolume(
            id: "/Volumes/\(name)",
            name: name,
            wholeDiskBSDName: disk,
            devicePath: path
        )
    }

    func testVolumeMatchesItsUsbDeviceByRegistryPath() {
        let ssd = device(
            "ssd",
            path: "IOService:/AppleUSBHostController/Hub/PortableSSD"
        )
        let volumes = [
            volume(
                "PortableSSD",
                path: "IOService:/AppleUSBHostController/Hub/PortableSSD/IOUSBMassStorageDriver/IOMedia@1"
            )
        ]

        let matches = USBVolumeMatcher.matches(devices: [ssd], volumes: volumes)
        XCTAssertEqual(matches["ssd"], volumes)
        XCTAssertEqual(
            USBVolumeMatcher.volumes(for: "ssd", devices: [ssd], volumes: volumes),
            volumes
        )
        XCTAssertEqual(
            USBVolumeMatcher.deviceID(
                for: volumes[0],
                in: [ssd, device("other", path: "IOService:/Other")]
            ),
            "ssd"
        )
    }

    func testDeepestUsbDeviceWins() {
        let child = device(
            "ssd",
            path: "IOService:/Hub/PortableSSD"
        )
        let hub = device(
            "hub",
            path: "IOService:/Hub",
            children: [child]
        )
        let volume = volume(
            "PortableSSD",
            path: "IOService:/Hub/PortableSSD/IOMedia@1"
        )

        let matches = USBVolumeMatcher.matches(devices: [hub], volumes: [volume])
        XCTAssertEqual(Array(matches.keys), ["ssd"])
        XCTAssertNil(matches["hub"])
    }

    func testVolumeWithoutUsbAncestorDoesNotMatch() {
        let ssd = device("ssd", path: "IOService:/Hub/PortableSSD")
        let volume = volume("Other", path: "IOService:/Internal/NVMe/IOMedia@1")

        XCTAssertTrue(USBVolumeMatcher.matches(devices: [ssd], volumes: [volume]).isEmpty)
    }

    func testVolumesWithTheSamePathPrefixButDifferentDeviceDoNotMatch() {
        let ssd = device("ssd", path: "IOService:/Hub/PortableSSD")
        let volume = volume("Impostor", path: "IOService:/Hub/PortableSSD2/IOMedia@1")

        XCTAssertTrue(USBVolumeMatcher.matches(devices: [ssd], volumes: [volume]).isEmpty)
    }

    func testProtectedVolumes() {
        XCTAssertTrue(USBVolumeSafety.isProtected(
            volumePath: "/",
            protectedPaths: ["/"]
        ))
        XCTAssertTrue(USBVolumeSafety.isProtected(
            volumePath: "/Volumes/Bento",
            protectedPaths: ["/Volumes/Bento/Bento.app"]
        ))
        XCTAssertTrue(USBVolumeSafety.isProtected(
            volumePath: "/Volumes/Bento/",
            protectedPaths: ["/", "/Users/ivan", "/Volumes/Bento/Bento.app"]
        ))
        XCTAssertFalse(USBVolumeSafety.isProtected(
            volumePath: "/Volumes/PortableSSD",
            protectedPaths: ["/", "/Users/ivan", "/Applications/Bento.app"]
        ))
    }

    func testMockVolumeMatchesTheMockSSD() {
        let matches = USBVolumeMatcher.matches(
            devices: USBDevice.mock,
            volumes: [USBVolume.mock]
        )

        XCTAssertEqual(matches.keys.first, "ssd")
        XCTAssertEqual(matches["ssd"], [USBVolume.mock])
    }

    func testEjectReportSummary() {
        XCTAssertTrue(EjectReport().isEmpty)
        XCTAssertFalse(EjectReport(ejected: ["SSD"]).isEmpty)
        XCTAssertTrue(EjectReport(ejected: ["SSD"]).isSuccess)
        XCTAssertFalse(EjectReport(ejected: ["SSD"], busy: ["HDD"]).isSuccess)
        XCTAssertFalse(EjectReport(failed: ["SSD: error"]).isSuccess)
    }
}

@MainActor
final class USBChangeTests: XCTestCase {
    private func device(_ id: String, children: [USBDevice] = []) -> USBDevice {
        USBDevice(
            id: id,
            name: id,
            subtitle: "Device",
            symbol: "cable.connector",
            children: children
        )
    }

    func testChangeReportsOnlyTopLevelConnections() {
        let child = device("child")
        let hub = device("hub", children: [child])

        let change = USBChange.between(old: [], new: [hub])
        XCTAssertEqual(change.connected, [hub])
        XCTAssertTrue(change.disconnected.isEmpty)
    }

    func testChangeReportsOnlyTopLevelDisconnections() {
        let child = device("child")
        let hub = device("hub", children: [child])

        let change = USBChange.between(old: [hub], new: [])
        XCTAssertTrue(change.connected.isEmpty)
        XCTAssertEqual(change.disconnected, [hub])
    }

    func testChangeIgnoresSiblingReorderWithinAHub() {
        let childA = device("a")
        let childB = device("b")
        let hub = device("hub", children: [childA, childB])

        let change = USBChange.between(
            old: [hub],
            new: [device("hub", children: [device("b"), device("a")])]
        )
        XCTAssertTrue(change.isEmpty)
    }

    func testSuppressedRefreshUpdatesDevicesWithoutAnEvent() {
        let first = device("one")
        let second = device("two")
        var current = [first]
        let model = USBModel(devices: [first], snapshot: { current })
        var events = 0
        model.onUSBChange = { _ in events += 1 }

        model.suppressChanges(for: 60)
        current = [second]
        model.refresh()

        XCTAssertEqual(model.devices, [second])
        XCTAssertEqual(events, 0)

        model.suppressChanges(for: -1)
        current = [first]
        model.refresh()

        XCTAssertEqual(events, 1)
    }
}
