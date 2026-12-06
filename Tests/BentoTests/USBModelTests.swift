import XCTest
@testable import BentoCore

@MainActor
final class USBModelTests: XCTestCase {
    private func device(_ id: String, hub: Bool = false, children: [USBDevice] = []) -> USBDevice {
        USBDevice(
            id: id,
            name: id,
            subtitle: "Device",
            symbol: "cable.connector",
            isHub: hub,
            children: children
        )
    }

    func testEmptySummary() {
        let model = USBModel(devices: [])
        XCTAssertEqual(model.totalCount, 0)
        XCTAssertEqual(model.hubCount, 0)
        XCTAssertEqual(model.summary, "none")
    }

    func testSummaryUsesSingularAndPluralWords() {
        XCTAssertEqual(USBModel(devices: [device("one")]).summary, "1 device")
        XCTAssertEqual(USBModel(devices: [device("one"), device("two")]).summary, "2 devices")
    }

    func testSummaryCountsNestedDevicesAndHubs() {
        let hub = device("hub", hub: true, children: [device("child-1"), device("child-2")])
        let model = USBModel(devices: [hub])

        XCTAssertEqual(model.totalCount, 3)
        XCTAssertEqual(model.hubCount, 1)
        XCTAssertEqual(model.summary, "3 devices · 1 hub")
    }

    func testSummaryPluralizesHubs() {
        let model = USBModel(devices: [device("hub-1", hub: true), device("hub-2", hub: true)])

        XCTAssertEqual(model.totalCount, 2)
        XCTAssertEqual(model.hubCount, 2)
        XCTAssertEqual(model.summary, "2 devices · 2 hubs")
    }

    func testMockDataSummary() {
        let model = USBModel(devices: USBDevice.mock)
        XCTAssertEqual(model.totalCount, 5)
        XCTAssertEqual(model.hubCount, 1)
        XCTAssertEqual(model.summary, "5 devices · 1 hub")
    }

    func testRefreshIgnoresUnchangedSnapshot() {
        let first = device("one")
        var current = [first]
        let model = USBModel(devices: [first], snapshot: { current })
        var changes = 0
        model.onDevicesChange = { changes += 1 }

        model.refresh()
        XCTAssertEqual(changes, 0)
        XCTAssertEqual(model.devices, [first])
    }

    func testRefreshPublishesAChangedSnapshot() {
        let first = device("one")
        let second = device("two")
        var current = [first]
        let model = USBModel(devices: [first], snapshot: { current })
        var changes = 0
        model.onDevicesChange = { changes += 1 }

        current = [second]
        model.refresh()

        XCTAssertEqual(changes, 1)
        XCTAssertEqual(model.devices, [second])
    }

    func testRefreshWithoutProviderIsANoOp() {
        let first = device("one")
        let model = USBModel(devices: [first])

        model.refresh()

        XCTAssertEqual(model.devices, [first])
    }

    func testExpandableWhenChildrenOrDetailsExist() {
        XCTAssertFalse(device("plain").isExpandable)
        XCTAssertTrue(device("hub", children: [device("child")]).isExpandable)
        XCTAssertTrue(
            USBDevice(
                id: "details",
                name: "details",
                subtitle: "Device",
                symbol: "cable.connector",
                details: [.init(label: "Vendor", value: "Bento")]
            ).isExpandable
        )
    }
}
