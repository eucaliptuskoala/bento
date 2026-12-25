import Foundation
import SwiftUI

/// Version-specific Liquid Glass APIs live in this file only. Feature views
/// should use the semantic surface below instead of checking macOS versions.
enum GlassSupport {
    private static let launchForcesLegacy: Bool = {
        if ProcessInfo.processInfo.arguments.contains("--legacy-glass") {
            return true
        }
        return ProcessInfo.processInfo.environment["BENTO_LEGACY_GLASS"] == "1"
    }()

    /// Offscreen previews use `cacheDisplay`, which cannot composite the
    /// WindowServer glass layer. Keep generated preview images readable.
    static var disableLiquidGlass = false

    /// A debug switch for comparing the Liquid Glass and legacy paths on the
    /// same machine. It is intentionally launch-argument based and has no UI.
    static var forceLegacy: Bool {
        disableLiquidGlass || launchForcesLegacy
    }
}

/// Glass for floating surfaces such as toasts. It is intentionally not used
/// for controls: the popover itself already provides the main glass layer, and
/// controls stay flat so Bento does not become a grid of rounded glass pills.
struct BentoGlassSurface: View {
    var cornerRadius: CGFloat = 11

    var body: some View {
        if #available(macOS 26.0, *), Theme.style == .native, !GlassSupport.forceLegacy {
            Color.clear
                .glassEffect(
                    .regular,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
        } else if Theme.style == .native {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
        } else {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Palette.card)
        }
    }
}
