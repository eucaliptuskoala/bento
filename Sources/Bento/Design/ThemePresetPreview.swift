import BentoCore
import SwiftUI

/// Split mini preview of a preset's light and dark palettes.
struct ThemePresetPreview: View {
    let preset: ThemePreset
    var height: CGFloat = 26

    var body: some View {
        HStack(spacing: 0) {
            half(preset.light)
            half(preset.dark)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .stroke(Palette.hairline, lineWidth: 0.5)
        )
        .accessibilityHidden(true)
    }

    private func half(_ palette: ThemePalette) -> some View {
        ZStack {
            Color(nsColor: palette.paper.nsColor)
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color(nsColor: palette.card.nsColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(Color(nsColor: palette.hairline.nsColor), lineWidth: 0.5)
                )
                .frame(width: 22, height: 16)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 2) {
                    Circle()
                        .fill(Color(nsColor: palette.accent.nsColor))
                        .frame(width: 4, height: 4)
                    Capsule()
                        .fill(Color(nsColor: palette.ink.nsColor))
                        .frame(width: 9, height: 2)
                }
                Capsule()
                    .fill(Color(nsColor: palette.success.nsColor))
                    .frame(width: 13, height: 2)
                Capsule()
                    .fill(Color(nsColor: palette.secondary.nsColor))
                    .frame(width: 10, height: 2)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
