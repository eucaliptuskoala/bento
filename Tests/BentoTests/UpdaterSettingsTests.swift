import XCTest
@testable import BentoCore

@MainActor
private final class FakeUpdaterController: UpdaterControlling {
    var automaticallyChecksForUpdates: Bool
    var lastUpdateCheckDate: Date?
    var canCheckForUpdates: Bool
    var checkForUpdatesCount = 0

    private var changeHandler: (@MainActor () -> Void)?

    init(
        automaticallyChecksForUpdates: Bool = true,
        lastUpdateCheckDate: Date? = nil,
        canCheckForUpdates: Bool = true
    ) {
        self.automaticallyChecksForUpdates = automaticallyChecksForUpdates
        self.lastUpdateCheckDate = lastUpdateCheckDate
        self.canCheckForUpdates = canCheckForUpdates
    }

    func checkForUpdates() {
        checkForUpdatesCount += 1
        lastUpdateCheckDate = Date()
        changeHandler?()
    }

    func setChangeHandler(_ handler: (@MainActor () -> Void)?) {
        changeHandler = handler
    }

    func simulateExternalChange() {
        changeHandler?()
    }
}

@MainActor
final class UpdaterSettingsTests: XCTestCase {
    func testInitialValuesComeFromUpdater() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let updater = FakeUpdaterController(
            automaticallyChecksForUpdates: false,
            lastUpdateCheckDate: date,
            canCheckForUpdates: true
        )

        let model = UpdaterSettingsModel(updater: updater)

        XCTAssertFalse(model.automaticallyChecksForUpdates)
        XCTAssertEqual(model.lastUpdateCheckDate, date)
        XCTAssertTrue(model.canCheckForUpdates)
    }

    func testTogglingWritesThrough() {
        let updater = FakeUpdaterController(automaticallyChecksForUpdates: true)
        let model = UpdaterSettingsModel(updater: updater)

        model.setAutomaticallyChecksForUpdates(false)

        XCTAssertFalse(updater.automaticallyChecksForUpdates)
        XCTAssertFalse(model.automaticallyChecksForUpdates)
    }

    func testCheckNowForwardsAndRefreshesDate() {
        let updater = FakeUpdaterController(lastUpdateCheckDate: nil)
        let model = UpdaterSettingsModel(updater: updater)

        model.checkForUpdates()

        XCTAssertEqual(updater.checkForUpdatesCount, 1)
        XCTAssertNotNil(model.lastUpdateCheckDate)
    }

    func testExternalChangesAreObserved() {
        let updater = FakeUpdaterController(automaticallyChecksForUpdates: false)
        let model = UpdaterSettingsModel(updater: updater)

        updater.automaticallyChecksForUpdates = true
        updater.canCheckForUpdates = false
        updater.simulateExternalChange()

        XCTAssertTrue(model.automaticallyChecksForUpdates)
        XCTAssertFalse(model.canCheckForUpdates)
    }
}
