import BentoCore
import SwiftUI

enum ColorPaneTab: String, CaseIterable {
    case pick, palette, contrast
}

@MainActor
final class ColorPaneState: ObservableObject {
    @Published var tab: ColorPaneTab = .pick
    @Published var format: ColorCopyFormat = .hex
    @Published var harmony: ColorHarmony = .complementary
    @Published var contrast = ContrastColors()

    struct ContrastColors {
        var text: BentoColor = .black
        var background: BentoColor = .white

        var ratio: Double { text.contrastRatio(with: background) }

        mutating func swap() {
            (text, background) = (background, text)
        }
    }

    func reset() {
        tab = .pick
        format = .hex
        harmony = .complementary
        contrast = ContrastColors()
    }
}

struct ColorPaneView: View {
    let model: ColorModel
    @ObservedObject var state: ColorPaneState
    var shortcutText: String? = nil
    let onBack: () -> Void
    let onPick: () -> Void
    let onCopy: (ColorCopyFormat) -> Void
    let onChooseColor: (BentoColor) -> Void
    let onExport: (PaletteFileFormat) -> Void

    @StateObject private var feedback = TimedFlag()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer().frame(height: 10)
            HStack(spacing: 18) {
                ForEach(ColorPaneTab.allCases, id: \.self) { tab in
                    PaneTabButton(
                        title: tab.rawValue,
                        accessibilityLabel: L10n.format(
                            "colorTabLabel",
                            L10n.t(tab.rawValue).capitalized
                        ),
                        isSelected: tab == state.tab
                    ) {
                        state.tab = tab
                    }
                }
                Spacer(minLength: 0)
            }
            Hairline()
            Spacer().frame(height: 12)

            switch state.tab {
            case .pick:
                pickPage
            case .palette:
                ColorPalettePage(model: model, onChooseColor: choose, onExport: onExport)
            case .contrast:
                ColorContrastPage(model: model, colors: $state.contrast)
            }
            Spacer(minLength: 0)
        }
        .padding(PanelMetrics.padding)
        .frame(
            width: PanelMetrics.width,
            height: PanelMetrics.colorHeight,
            alignment: .topLeading
        )
        .background(BentoSurface())
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            SectionHeader("COLOR")
            if feedback.isOn {
                Text("copied")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.matcha)
            }
            Spacer(minLength: 0)
            ActionText(title: "back", color: Palette.secondary) {
                onBack()
            }
        }
    }

    private var pickPage: some View {
        VStack(alignment: .leading, spacing: 8) {
            ColorSwatchView(color: model.current)
            PickButton(shortcutText: shortcutText, action: onPick)

            HStack(spacing: 8) {
                HexField(currentHex: model.current?.hex ?? "") { raw in
                    guard let color = BentoColor(hex: raw) else { return false }
                    choose(color)
                    return true
                }

                let isPinned = model.current.map(model.isPinned) ?? false
                let atLimit = model.pinned.count >= ColorModel.maxPinned && !isPinned
                Button {
                    guard let color = model.current else { return }
                    if isPinned { model.unpin(color) } else { model.pin(color) }
                } label: {
                    Label(
                        L10n.t(isPinned ? "unpin" : "pin"),
                        systemImage: isPinned ? "pin.slash" : "pin"
                    )
                    .font(Typo.small)
                    .foregroundStyle(atLimit || model.current == nil ? Palette.secondary : Palette.ink)
                    .frame(width: 94, height: 26)
                    .background(Palette.selection, in: RoundedRectangle(cornerRadius: 7))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(model.current == nil || atLimit)
                .help(L10n.t(atLimit
                    ? "Unpin a color to make room"
                    : (isPinned ? "Unpin current color" : "Pin current color")))
            }

            copyFormats
            Hairline().padding(.vertical, 2)
            harmonies
        }
    }

    private var copyFormats: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 2) {
                ForEach(ColorCopyFormat.allCases, id: \.self) { format in
                    Chip(
                        title: format.rawValue,
                        isSelected: state.format == format,
                        horizontalPadding: 4
                    ) {
                        guard model.current != nil else { return }
                        onCopy(format)
                        feedback.flash()
                    }
                    .frame(maxWidth: .infinity)
                    .disabled(model.current == nil)
                    .help(L10n.format("Copy %@", format.rawValue))
                    .accessibilityLabel(L10n.format("Copy %@", format.rawValue))
                }
            }

            Text(model.current.map { state.format.text(for: $0) }
                ?? L10n.t("Pick a color to copy its value."))
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 34)
                .padding(.horizontal, 9)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 7))
        }
    }

    private var harmonies: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                SectionHeader("HARMONY")
                Menu {
                    ForEach(ColorHarmony.allCases, id: \.self) { harmony in
                        Button(L10n.t(harmony.rawValue).capitalized) { state.harmony = harmony }
                    }
                } label: {
                    Text(L10n.t(state.harmony.rawValue))
                        .font(Typo.small)
                        .foregroundStyle(Palette.ink)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityLabel(L10n.t("Color harmony"))
                .accessibilityValue(L10n.t(state.harmony.rawValue))
            }

            if let color = model.current {
                HStack(spacing: 6) {
                    ForEach(Array(state.harmony.swatches(from: color).enumerated()), id: \.offset) { index, swatch in
                        Button {
                            choose(swatch)
                        } label: {
                            VStack(spacing: 4) {
                                ColorTile(color: swatch).frame(height: 25)
                                Text(swatch.hex)
                                    .font(Typo.monoSmall)
                                    .foregroundStyle(Palette.ink)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.format(
                            index == 0 ? "Base color %@" : "Harmony color %@",
                            swatch.hex
                        ))
                        .help(L10n.format("Choose and copy %@", swatch.hex))
                    }
                }
            } else {
                Text("Pick a color to see its harmonies.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .frame(height: 43)
            }
        }
    }

    private func choose(_ color: BentoColor) {
        onChooseColor(color)
        feedback.flash()
    }
}

struct ColorTile: View {
    let color: BentoColor
    var isSelected = false

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(color.swiftUIColor)
            .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(
                        isSelected ? Palette.persimmon : Palette.hairline,
                        lineWidth: isSelected ? 2 : 0.5
                    )
                if isSelected {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(color.prefersDarkForeground ? .black : .white, lineWidth: 1)
                        .padding(2)
                }
            }
            .accessibilityHidden(true)
    }
}

private struct ColorSwatchView: View {
    let color: BentoColor?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color?.swiftUIColor ?? Palette.selection)

            if let color {
                Text(color.hex)
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .tracking(0.6)
                    .foregroundStyle(color.prefersDarkForeground ? Color.black : Color.white)
            } else {
                Text("no color yet")
                    .font(Typo.small)
                    .foregroundStyle(Palette.secondary)
            }
        }
        .frame(height: 62)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Palette.hairline, lineWidth: 0.5)
        )
        .accessibilityLabel(color.map { L10n.format("Current color %@", $0.hex) }
            ?? L10n.t("No color selected"))
    }
}

private struct PickButton: View {
    let shortcutText: String?
    let action: () -> Void

    @StateObject private var hover = HoverState()

    private var helpText: String {
        guard let shortcutText else {
            return L10n.t("Pick a color from the screen and copy its HEX")
        }
        return L10n.format(
            "Pick a color from the screen and copy its HEX (%@)",
            shortcutText
        )
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "eyedropper")
                    .font(.system(size: 12, weight: .medium))
                Text("pick from screen")
                    .font(Typo.action)
                Spacer(minLength: 0)
                if let shortcutText {
                    Text(shortcutText)
                        .font(Typo.badge)
                        .foregroundStyle(Palette.secondary)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(hover.isHovering ? Palette.persimmon : Palette.ink)
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(hover.isHovering ? Palette.selection : Palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Palette.hairline, lineWidth: 0.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .help(helpText)
        .accessibilityLabel(L10n.t("Pick a color from the screen and copy its HEX"))
        .accessibilityHint(helpText)
    }
}

private struct HexField: View {
    let currentHex: String
    let onSubmit: (String) -> Bool

    @StateObject private var state = HexFieldState()
    @StateObject private var invalid = TimedFlag()

    var body: some View {
        HStack(spacing: 8) {
            Text("HEX")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)
                .frame(width: 28, alignment: .leading)

            TextField("#RRGGBB", text: $state.text)
                .textFieldStyle(.plain)
                .font(Typo.monoSmall)
                .foregroundStyle(Palette.ink)
                .onSubmit(submit)
                .accessibilityLabel(L10n.t("HEX color"))

            Image(systemName: "arrow.turn.down.left")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(Palette.secondary.opacity(0.8))
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Palette.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(
                    invalid.isOn ? Palette.persimmon : Palette.hairline,
                    lineWidth: invalid.isOn ? 1 : 0.5
                )
        )
        .onAppear { state.text = currentHex }
        .onChange(of: currentHex) { _, newValue in
            state.text = newValue
        }
    }

    private func submit() {
        if onSubmit(state.text) {
            state.text = BentoColor(hex: state.text)?.hex ?? currentHex
        } else {
            invalid.flash()
            state.text = currentHex
        }
    }
}

private final class HexFieldState: ObservableObject {
    @Published var text = ""
}

final class TimedFlag: ObservableObject {
    @Published private(set) var isOn = false

    private var task: Task<Void, Never>?

    func flash(duration: TimeInterval = 1.1) {
        task?.cancel()
        isOn = true
        task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.isOn = false
        }
    }

    deinit {
        task?.cancel()
    }
}
