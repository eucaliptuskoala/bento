import Combine
import Foundation

@MainActor
public protocol UpdaterControlling: AnyObject {
    var automaticallyChecksForUpdates: Bool { get set }
    var lastUpdateCheckDate: Date? { get }
    var canCheckForUpdates: Bool { get }
    func checkForUpdates()
    func setChangeHandler(_ handler: (@MainActor () -> Void)?)
}

@MainActor
public final class UpdaterSettingsModel: ObservableObject {
    @Published public private(set) var automaticallyChecksForUpdates: Bool
    @Published public private(set) var lastUpdateCheckDate: Date?
    @Published public private(set) var canCheckForUpdates: Bool

    private let updater: any UpdaterControlling

    public init(updater: any UpdaterControlling) {
        self.updater = updater
        self.automaticallyChecksForUpdates = updater.automaticallyChecksForUpdates
        self.lastUpdateCheckDate = updater.lastUpdateCheckDate
        self.canCheckForUpdates = updater.canCheckForUpdates
        updater.setChangeHandler { [weak self] in
            self?.refresh()
        }
    }

    public func setAutomaticallyChecksForUpdates(_ value: Bool) {
        updater.automaticallyChecksForUpdates = value
        refresh()
    }

    public func checkForUpdates() {
        updater.checkForUpdates()
        refresh()
    }

    public func refresh() {
        automaticallyChecksForUpdates = updater.automaticallyChecksForUpdates
        lastUpdateCheckDate = updater.lastUpdateCheckDate
        canCheckForUpdates = updater.canCheckForUpdates
    }
}
