import AppKit
import BentoCore

extension SettingsStore {
    func applyAppearance() {
        Theme.style = appearance == .native ? .native : .bento
        // Bento's paper theme follows the system light/dark setting; the macOS
        // theme relies on the popover's own glass material. Neither should
        // force an app-wide appearance.
        NSApplication.shared.appearance = nil
    }

    static var availableSoundNames: [String] {
        soundNames.filter { NSSound(named: NSSound.Name($0)) != nil }
    }
}
