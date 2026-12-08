import Combine
import Foundation

public enum LoginItemStatus: Equatable, Sendable {
    case enabled
    case requiresApproval
    case notRegistered
    case notFound
    case unknown

    public var isRegistered: Bool {
        self == .enabled || self == .requiresApproval
    }

    public var needsApproval: Bool {
        self == .requiresApproval
    }
}

@MainActor
public protocol LoginItemControlling: AnyObject {
    var status: LoginItemStatus { get }
    func register() throws
    func unregister() throws
    func openSystemSettings()
}

@MainActor
public final class LoginItemModel: ObservableObject {
    @Published public private(set) var status: LoginItemStatus
    @Published public private(set) var lastError: String?

    private let controller: any LoginItemControlling

    public init(controller: any LoginItemControlling) {
        self.controller = controller
        self.status = controller.status
    }

    public var isEnabled: Bool { status.isRegistered }
    public var needsApproval: Bool { status.needsApproval }

    public func refresh() {
        let newStatus = controller.status
        guard newStatus != status else { return }
        status = newStatus
        if newStatus.isRegistered {
            lastError = nil
        }
    }

    public func setEnabled(_ enabled: Bool) {
        lastError = nil
        do {
            if enabled {
                try controller.register()
            } else {
                try controller.unregister()
            }
        } catch {
            lastError = error.localizedDescription
        }
        refresh()
    }

    public func openSystemSettings() {
        controller.openSystemSettings()
    }
}
