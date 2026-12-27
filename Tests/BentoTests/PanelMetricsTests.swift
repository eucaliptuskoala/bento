import XCTest
@testable import BentoCore

@MainActor
final class PanelMetricsTests: XCTestCase {
    private func makeModel(
        devices: [USBDevice],
        expanded: Set<String> = []
    ) -> AppModel {
        let suite = "Bento.PanelMetricsTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let settings = SettingsStore(defaults: defaults)
        let model = AppModel(
            usb: USBModel(devices: devices),
            sleepAssertion: NoopSleepAssertion(),
            settings: settings,
            color: ColorModel(defaults: defaults)
        )
        model.expandedDeviceIDs = expanded
        return model
    }

    private func device(_ id: String, details: Int = 0) -> USBDevice {
        USBDevice(
            id: id,
            name: id,
            subtitle: "Device",
            symbol: "cable.connector",
            details: (0..<details).map {
                .init(label: "Field \($0)", value: "Value \($0)")
            }
        )
    }

    func testEmptyListUsesCompactHeight() {
        let model = makeModel(devices: [])

        XCTAssertEqual(PanelMetrics.deviceListHeight(for: model), 40)
        XCTAssertEqual(PanelMetrics.panelHeight(for: model), 368)
        XCTAssertFalse(PanelMetrics.devicesNeedScrolling(model))
    }

    func testOneDeviceAddsAPaddedRow() {
        let model = makeModel(devices: [device("one")])

        XCTAssertEqual(PanelMetrics.rawDeviceListHeight(for: model), 50)
        XCTAssertEqual(PanelMetrics.deviceListHeight(for: model), 50)
        XCTAssertEqual(PanelMetrics.panelHeight(for: model), 378)
        XCTAssertFalse(PanelMetrics.devicesNeedScrolling(model))
    }

    func testRowsHaveHairlineSeparators() {
        let model = makeModel(devices: [device("one"), device("two")])

        XCTAssertEqual(PanelMetrics.rawDeviceListHeight(for: model), 88.5)
        XCTAssertEqual(PanelMetrics.panelHeight(for: model), 416.5, accuracy: 0.001)
    }

    func testListStopsGrowingAtTheMaximumHeight() {
        let devices = (0..<5).map { device("device-\($0)") }
        let model = makeModel(devices: devices)

        XCTAssertEqual(PanelMetrics.rawDeviceListHeight(for: model), 204)
        XCTAssertEqual(PanelMetrics.deviceListHeight(for: model), 166)
        XCTAssertEqual(PanelMetrics.panelHeight(for: model), 494)
        XCTAssertTrue(PanelMetrics.devicesNeedScrolling(model))
    }

    func testFourRowsStillFitWithoutScrolling() {
        let devices = (0..<4).map { device("device-\($0)") }
        let model = makeModel(devices: devices)

        XCTAssertEqual(PanelMetrics.rawDeviceListHeight(for: model), 165.5)
        XCTAssertFalse(PanelMetrics.devicesNeedScrolling(model))
    }

    func testExpandingAHubAddsItsChildren() {
        let child = device("child")
        let hub = USBDevice(
            id: "hub",
            name: "Hub",
            subtitle: "Hub",
            symbol: "square.grid.2x2",
            isHub: true,
            children: [child]
        )

        let collapsed = makeModel(devices: [hub])
        XCTAssertEqual(PanelMetrics.rawDeviceListHeight(for: collapsed), 50)

        let expanded = makeModel(devices: [hub], expanded: ["hub"])
        XCTAssertEqual(PanelMetrics.rawDeviceListHeight(for: expanded), 88)
    }

    func testExpandedDetailsAddTheirHeight() {
        let child = device("child", details: 2)
        let hub = USBDevice(
            id: "hub",
            name: "Hub",
            subtitle: "Hub",
            symbol: "square.grid.2x2",
            isHub: true,
            children: [child]
        )

        let model = makeModel(devices: [hub], expanded: ["hub", "child"])
        // 12 padding + hub 38 + child 38 + details (2*14 + 1*3 + 8)
        XCTAssertEqual(PanelMetrics.rawDeviceListHeight(for: model), 127)
        XCTAssertEqual(PanelMetrics.panelHeight(for: model), 455)
    }

    func testPanelNoticeAddsItsHeight() {
        let model = makeModel(devices: [device("one")])
        let baseHeight = PanelMetrics.panelHeight(for: model)

        model.notice = PanelNotice(
            title: "USB connected",
            body: "Portable SSD",
            symbol: "cable.connector"
        )
        XCTAssertEqual(
            PanelMetrics.panelHeight(for: model),
            baseHeight + PanelMetrics.noticeHeight
        )

        model.clearNotice()
        XCTAssertEqual(PanelMetrics.panelHeight(for: model), baseHeight)
    }

    func testDisablingAwakeRemovesItsSectionAndSeparator() {
        let model = makeModel(devices: [])
        model.settings.setFeature(.awake, enabled: false)

        XCTAssertEqual(
            PanelMetrics.panelHeight(for: model),
            277.5,
            accuracy: 0.001
        )
    }

    func testDisablingFocusShrinksThePanel() {
        let model = makeModel(devices: [])
        model.settings.setFeature(.focus, enabled: false)

        XCTAssertEqual(
            PanelMetrics.panelHeight(for: model),
            202.5,
            accuracy: 0.001
        )
    }

    func testDisablingDevicesShrinksThePanelAndStopsScrolling() {
        let devices = (0..<5).map { device("device-\($0)") }
        let model = makeModel(devices: devices)
        XCTAssertTrue(PanelMetrics.devicesNeedScrolling(model))

        model.settings.setFeature(.devices, enabled: false)

        XCTAssertFalse(PanelMetrics.devicesNeedScrolling(model))
        XCTAssertEqual(
            PanelMetrics.panelHeight(for: model),
            281.5,
            accuracy: 0.001
        )
    }

    func testOnlyDevicesEnabledHasNoSeparators() {
        let model = makeModel(devices: [])
        model.settings.setFeature(.focus, enabled: false)
        model.settings.setFeature(.awake, enabled: false)
        model.settings.setFeature(.color, enabled: false)

        // 24 padding + 18 footer + 8 gap + 22 header + 40 empty list
        XCTAssertEqual(PanelMetrics.panelHeight(for: model), 112)
    }

    func testOnlyColorEnabledKeepsTheFooter() {
        let model = makeModel(devices: [])
        model.settings.setFeature(.focus, enabled: false)
        model.settings.setFeature(.awake, enabled: false)
        model.settings.setFeature(.devices, enabled: false)

        // 12 padding + 18 footer + 8 gap
        XCTAssertEqual(PanelMetrics.panelHeight(for: model), 50)
    }

    func testNoticeStillAddsHeightWhenModulesAreDisabled() {
        let model = makeModel(devices: [])
        model.settings.setFeature(.awake, enabled: false)
        let base = PanelMetrics.panelHeight(for: model)

        model.notice = PanelNotice(
            title: "USB connected",
            body: "Portable SSD",
            symbol: "cable.connector"
        )

        XCTAssertEqual(
            PanelMetrics.panelHeight(for: model),
            base + PanelMetrics.noticeHeight
        )
    }

    func testEjectableVolumesAreMatchedOnTheModel() {
        let suite = "Bento.PanelMetricsTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let model = AppModel(
            usb: USBModel(devices: USBDevice.mock),
            sleepAssertion: NoopSleepAssertion(),
            settings: SettingsStore(defaults: defaults),
            color: ColorModel(defaults: defaults),
            volumeProvider: { [USBVolume.mock] }
        )

        XCTAssertTrue(model.hasEjectableVolumes)
        XCTAssertTrue(model.canEject(deviceID: "ssd"))
        XCTAssertFalse(model.canEject(deviceID: "keyboard"))
        XCTAssertEqual(model.volumes(for: "ssd"), [USBVolume.mock])
    }
}
