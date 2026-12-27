import AppKit
import BentoCore
import Combine

/// Applies the language choice and offers to restart Bento.
///
/// The restart is required because SwiftUI resolves localized text literals
/// against the bundle once per process; changing `AppleLanguages` at runtime
/// does not re-read them.
final class LanguageSettingsModel: ObservableObject {
    @Published private(set) var language: AppLanguage
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        language = LanguagePreference.current(in: defaults)
    }

    func select(_ language: AppLanguage) {
        guard language != self.language else { return }
        LanguagePreference.apply(language, in: defaults)
        self.language = language
        offerRelaunch()
    }

    private func offerRelaunch() {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = L10n.t("Relaunch Bento?")
        alert.informativeText = L10n.t("The language changes after Bento restarts.")
        alert.addButton(withTitle: L10n.t("Relaunch"))
        alert.addButton(withTitle: L10n.t("Later"))

        guard alert.runModal() == .alertFirstButtonReturn else { return }
        relaunch()
    }

    private func relaunch() {
        let url = Bundle.main.bundleURL
        guard url.pathExtension == "app" else { return }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            guard error == nil else { return }
            DispatchQueue.main.async {
                NSApp.terminate(nil)
            }
        }
    }
}
