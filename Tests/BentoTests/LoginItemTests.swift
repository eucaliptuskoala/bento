import XCTest
@testable import BentoCore

@MainActor
private final class FakeLoginItemController: LoginItemControlling {
    var status: LoginItemStatus
    var registerError: Error?
    var unregisterError: Error?
    var openSystemSettingsCount = 0

    init(status: LoginItemStatus) {
        self.status = status
    }

    func register() throws {
        if let registerError { throw registerError }
        status = .enabled
    }

    func unregister() throws {
        if let unregisterError { throw unregisterError }
        status = .notRegistered
    }

    func openSystemSettings() {
        openSystemSettingsCount += 1
    }
}

@MainActor
final class LoginItemTests: XCTestCase {
    func testInitialStateComesFromController() {
        let model = LoginItemModel(controller: FakeLoginItemController(status: .enabled))
        XCTAssertTrue(model.isEnabled)
        XCTAssertFalse(model.needsApproval)
        XCTAssertNil(model.lastError)
    }

    func testEnablingRegistersAndRefreshesStatus() {
        let controller = FakeLoginItemController(status: .notRegistered)
        let model = LoginItemModel(controller: controller)

        model.setEnabled(true)

        XCTAssertTrue(model.isEnabled)
        XCTAssertNil(model.lastError)
    }

    func testDisablingUnregisters() {
        let controller = FakeLoginItemController(status: .enabled)
        let model = LoginItemModel(controller: controller)

        model.setEnabled(false)

        XCTAssertFalse(model.isEnabled)
        XCTAssertEqual(model.status, .notRegistered)
    }

    func testApprovalStateIsSurfaced() {
        let controller = FakeLoginItemController(status: .requiresApproval)
        let model = LoginItemModel(controller: controller)

        XCTAssertTrue(model.isEnabled)
        XCTAssertTrue(model.needsApproval)

        model.openSystemSettings()
        XCTAssertEqual(controller.openSystemSettingsCount, 1)
    }

    func testRegisterFailureIsReportedAndStatusRefreshed() {
        let controller = FakeLoginItemController(status: .notRegistered)
        controller.registerError = NSError(
            domain: "BentoTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Operation not permitted"]
        )
        let model = LoginItemModel(controller: controller)

        model.setEnabled(true)

        XCTAssertFalse(model.isEnabled)
        XCTAssertEqual(model.lastError, "Operation not permitted")
    }

    func testRefreshPicksUpExternalChanges() {
        let controller = FakeLoginItemController(status: .notRegistered)
        let model = LoginItemModel(controller: controller)

        controller.status = .requiresApproval
        model.refresh()

        XCTAssertTrue(model.needsApproval)
    }

    func testExternalApprovalClearsPreviousError() {
        let controller = FakeLoginItemController(status: .notRegistered)
        controller.registerError = NSError(
            domain: "BentoTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Operation not permitted"]
        )
        let model = LoginItemModel(controller: controller)
        model.setEnabled(true)
        XCTAssertNotNil(model.lastError)

        controller.status = .enabled
        model.refresh()

        XCTAssertTrue(model.isEnabled)
        XCTAssertNil(model.lastError)
    }
}
