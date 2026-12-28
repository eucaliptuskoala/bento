import BentoCore
import Foundation

enum ThemeStyle {
    case bento
    case native
}

enum Theme {
    /// Visual language applied to the panel and the settings pane.
    /// `SettingsStore.applyAppearance()` sets this before views are built.
    static var style: ThemeStyle = .bento

    /// Curated palette used by the Bento style. Native ignores it.
    static var preset: ThemePreset = .paper
}
