import BentoCore
import Foundation

@MainActor
final class PreviewDiskEjector: DiskEjecting {
    func eject(wholeDiskBSDName: String) async -> EjectOutcome {
        try? await Task.sleep(nanoseconds: 400_000_000)
        return .ejected
    }
}

@MainActor
final class PreviewLoginItemController: LoginItemControlling {
    var status: LoginItemStatus

    init(status: LoginItemStatus = .enabled) {
        self.status = status
    }

    func register() throws {
        status = .enabled
    }

    func unregister() throws {
        status = .notRegistered
    }

    func openSystemSettings() {}
}

@MainActor
final class PreviewUpdaterController: UpdaterControlling {
    var automaticallyChecksForUpdates = true
    var lastUpdateCheckDate: Date? = Date().addingTimeInterval(-3600)
    var canCheckForUpdates = true

    private var changeHandler: (@MainActor () -> Void)?

    func checkForUpdates() {
        lastUpdateCheckDate = Date()
        changeHandler?()
    }

    func setChangeHandler(_ handler: (@MainActor () -> Void)?) {
        changeHandler = handler
    }
}
