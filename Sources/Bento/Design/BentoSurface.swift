import SwiftUI

private struct GlassDarkeningKey: EnvironmentKey {
    static let defaultValue: Double = 0
}

extension EnvironmentValues {
    /// Strength of the neutral dimming layer drawn over the system glass in
    /// the macOS appearance. 0 leaves the system material untouched; 1 is the
    /// maximum darkening.
    var glassDarkening: Double {
        get { self[GlassDarkeningKey.self] }
        set { self[GlassDarkeningKey.self] = newValue }
    }
}

struct BentoSurface: View {
    @Environment(\.glassDarkening) private var glassDarkening

    var body: some View {
        switch Theme.style {
        case .native:
            Palette.glassDimming.opacity(glassDarkening)
        case .bento:
            Palette.paper
        }
    }
}
