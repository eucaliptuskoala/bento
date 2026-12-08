import SwiftUI

private struct GlassOpacityKey: EnvironmentKey {
    static let defaultValue: Double = 0
}

extension EnvironmentValues {
    /// Opacity of the neutral tint drawn over the macOS popover glass.
    var glassOpacity: Double {
        get { self[GlassOpacityKey.self] }
        set { self[GlassOpacityKey.self] = newValue }
    }
}

struct BentoSurface: View {
    @Environment(\.glassOpacity) private var glassOpacity

    var body: some View {
        switch Theme.style {
        case .native:
            Palette.glassTint.opacity(glassOpacity)
        case .bento:
            Palette.paper
        }
    }
}
