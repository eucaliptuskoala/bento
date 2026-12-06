import AppKit
import BentoCore

extension SettingsStore {
    func applyAppearance() {
        Theme.style = appearance == .native ? .native : .bento

        switch appearance {
        case .native, .system:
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
