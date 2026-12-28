import AppKit
import BentoCore

extension SettingsStore {
    func applyAppearance() {
        Theme.style = appearance == .native ? .native : .bento
        Theme.preset = themePreset

        guard appearance == .bento else {
            // The native surface follows the system appearance, like the menu bar.
            NSApplication.shared.appearance = nil
            return
        }

        switch theme {
        case .system:
            NSApplication.shared.appearance = nil
        case .light:
            NSApplication.shared.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        }
    }

    static var availableSoundNames: [String] {
        soundNames.filter { NSSound(named: NSSound.Name($0)) != nil }
    }
}
