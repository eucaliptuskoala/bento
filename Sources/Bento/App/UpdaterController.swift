import BentoCore
import Combine
import Sparkle

@MainActor
final class SparkleUpdaterController: UpdaterControlling {
    private final class DelegateProxy: NSObject, SPUUpdaterDelegate {
        var onChange: (@MainActor () -> Void)?

        nonisolated func updater(
            _ updater: SPUUpdater,
            didFinishUpdateCycleFor updateCheck: SPUUpdateCheck,
            error: (any Error)?
        ) {
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    self?.onChange?()
                }
            }
        }
    }

    private let delegateProxy: DelegateProxy
    private let controller: SPUStandardUpdaterController
    private var changeHandler: (@MainActor () -> Void)?
    private var cancellables: Set<AnyCancellable> = []

    init() {
        let proxy = DelegateProxy()
        self.delegateProxy = proxy
        self.controller = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: proxy,
            userDriverDelegate: nil
        )

        // Do not override automaticallyChecksForUpdates here: Sparkle persists
        // the user's choice, and Info.plist only seeds the first-launch default.
        controller.updater.automaticallyDownloadsUpdates = false
        controller.updater.updateCheckInterval = 24 * 60 * 60

        delegateProxy.onChange = { [weak self] in
            self?.changeHandler?()
        }

        controller.updater.publisher(for: \.automaticallyChecksForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.changeHandler?()
                }
            }
            .store(in: &cancellables)

        controller.updater.publisher(for: \.canCheckForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.changeHandler?()
                }
            }
            .store(in: &cancellables)
    }

    var automaticallyChecksForUpdates: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set { controller.updater.automaticallyChecksForUpdates = newValue }
    }

    var lastUpdateCheckDate: Date? {
        controller.updater.lastUpdateCheckDate
    }

    var canCheckForUpdates: Bool {
        controller.updater.canCheckForUpdates
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }

    func setChangeHandler(_ handler: (@MainActor () -> Void)?) {
        changeHandler = handler
    }
}
