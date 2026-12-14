import BentoCore
import SwiftUI

struct ColorContrastPage: View {
    let model: ColorModel
    @Binding var colors: ColorPaneState.ContrastColors

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 8) {
                colorSlot("Text", selection: $colors.text)
                ActionIcon(systemName: "arrow.left.arrow.right", help: "Swap text and background") {
                    colors.swap()
                }
                .padding(.bottom, 6)
                colorSlot("Background", selection: $colors.background)
            }

            HStack(alignment: .center, spacing: 14) {
                samples
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 4) {
                    Text("CONTRAST RATIO")
                        .font(Typo.section)
                        .tracking(Typo.sectionTracking)
                        .foregroundStyle(Palette.secondary)
                    Text(ratioText)
                        .font(.system(size: 24, weight: .regular).monospacedDigit())
                        .foregroundStyle(Palette.ink)
                        .accessibilityLabel(L10n.format("Contrast ratio %@", ratioText))
                }
                .frame(width: 112, alignment: .leading)
            }

            Hairline()
            SectionHeader("WCAG 2.2", trailing: "text contrast")
            results
            Text("Large text: 18 pt or 14 pt bold and up.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)
        }
    }

    private var ratioText: String {
        // Avoid showing a failure rounded up to the passing threshold.
        let ratio = (colors.ratio * 100).rounded(.down) / 100
        return String(format: "%.2f:1", locale: .current, ratio)
    }

    private var samples: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Aa")
                .font(.system(size: 27, weight: .semibold))
            Text("Sample text")
                .font(Typo.body)
        }
        .foregroundStyle(colors.text.swiftUIColor)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .frame(height: 76)
        .background(colors.background.swiftUIColor, in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.hairline, lineWidth: 0.5)
        }
        .accessibilityHidden(true)
    }

    private func colorSlot(_ title: String, selection: Binding<BentoColor>) -> some View {
        let color = selection.wrappedValue
        return VStack(alignment: .leading, spacing: 6) {
            SectionHeader(L10n.t(title).uppercased())
            HStack(spacing: 6) {
                ColorTile(color: color).frame(width: 17, height: 17)
                Menu {
                    if let current = model.current {
                        Button(L10n.format("Current (%@)", current.hex)) {
                            selection.wrappedValue = current
                        }
                        Divider()
                    }
                    Button("White (#FFFFFF)") { selection.wrappedValue = .white }
                    Button("Black (#000000)") { selection.wrappedValue = .black }
                    if !model.pinned.isEmpty {
                        Menu("Pinned") { colorChoices(model.pinned, selection: selection) }
                    }
                    if !model.recents.isEmpty {
                        Menu("Recent") { colorChoices(model.recents, selection: selection) }
                    }
                } label: {
                    Text(color.hex)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Palette.ink)
                }
                .menuStyle(.borderlessButton)
                .accessibilityLabel(L10n.format("colorSlotLabel", L10n.t(title)))
                .accessibilityValue(color.hex)
            }
            .padding(.leading, 7)
            .padding(.trailing, 3)
            .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 7))
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(Palette.hairline, lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
        }
    }

    private func colorChoices(_ entries: [ColorEntry], selection: Binding<BentoColor>) -> some View {
        ForEach(entries) { entry in
            let title = entry.name.map { "\($0) (\(entry.color.hex))" } ?? entry.color.hex
            Button(title) { selection.wrappedValue = entry.color }
        }
    }

    private var results: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Color.clear.frame(width: 46, height: 1).accessibilityHidden(true)
                Text("Normal text").frame(maxWidth: .infinity, alignment: .leading)
                Text("Large text").frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(Typo.small)
            .foregroundStyle(Palette.secondary)
            resultRow("AA", normal: .aaNormal, large: .aaLarge)
            resultRow("AAA", normal: .aaaNormal, large: .aaaLarge)
        }
    }

    private func resultRow(_ level: String, normal: ContrastRequirement, large: ContrastRequirement) -> some View {
        HStack(spacing: 8) {
            Text(level)
                .font(Typo.action)
                .foregroundStyle(Palette.ink)
                .frame(width: 46, alignment: .leading)
                .accessibilityHidden(true)
            resultBadge(normal, label: L10n.format("levelNormalText", level))
            resultBadge(large, label: L10n.format("levelLargeText", level))
        }
    }

    private func resultBadge(_ requirement: ContrastRequirement, label: String) -> some View {
        let passes = requirement.isMet(by: colors.ratio)
        let threshold = "\(requirement.minimumRatio.formatted()):1"
        return HStack(spacing: 5) {
            Image(systemName: passes ? "checkmark" : "xmark")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(passes ? Palette.matcha : Palette.persimmon)
            Text(L10n.t(passes ? "Pass" : "Fail"))
                .font(Typo.small)
                .foregroundStyle(Palette.ink)
            Spacer(minLength: 0)
            Text(threshold)
                .font(Typo.caption.monospacedDigit())
                .foregroundStyle(Palette.secondary)
        }
        .padding(.horizontal, 7)
        .frame(height: 24)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.format(
            "contrastResultLabel",
            label,
            L10n.t(passes ? "pass" : "fail"),
            threshold
        ))
    }
}
