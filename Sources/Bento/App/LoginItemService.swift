import BentoCore
import ServiceManagement

@MainActor
final class SMAppServiceLoginItem: LoginItemControlling {
    private let service: SMAppService

    init(service: SMAppService = .mainApp) {
        self.service = service
    }

    var status: LoginItemStatus {
        switch service.status {
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        case .notRegistered:
            return .notRegistered
        case .notFound:
            return .notFound
        @unknown default:
            return .unknown
        }
    }

    func register() throws {
        try service.register()
    }

    func unregister() throws {
        do {
            try service.unregister()
        } catch {
            let nsError = error as NSError
            if nsError.code == kSMErrorJobNotFound {
                return
            }
            throw error
        }
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
