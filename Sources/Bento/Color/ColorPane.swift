import BentoCore
import SwiftUI

struct ColorPaneView: View {
    let model: ColorModel
    let onBack: () -> Void
    let onPick: () -> Void
    let onCopy: (String) -> Void
    let onChooseColor: (BentoColor) -> Void
    let onClearRecents: () -> Void

    @StateObject private var feedback = TimedFlag()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            Spacer().frame(height: 14)
            Hairline()
            Spacer().frame(height: 14)

            ColorSwatchView(color: model.current)
            Spacer().frame(height: 10)

            PickButton(action: onPick)
            Text("Picked colors are copied as HEX.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .padding(.top, 7)

            Spacer().frame(height: 12)
            HexField(currentHex: model.current?.hex ?? "") { raw in
                guard let color = BentoColor(hex: raw) else { return false }
                onChooseColor(color)
                feedback.flash()
                return true
            }

            Spacer().frame(height: 6)
            CopyRow(label: "RGB", value: model.current?.rgbText ?? "—") {
                copy(model.current?.rgbText)
            }
            CopyRow(label: "HSL", value: model.current?.hslText ?? "—") {
                copy(model.current?.hslText)
            }

            Spacer().frame(height: 14)
            recentsHeader
            Spacer().frame(height: 8)
            recents
            Spacer(minLength: 10)
            Text("The last \(ColorModel.maxRecents) colors are kept between launches.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.7))
        }
        .padding(16)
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
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
            ActionText(title: "back", color: Palette.secondary) {
                onBack()
            }
        }
        .animation(.easeOut(duration: 0.12), value: feedback.isOn)
    }

    private var recentsHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("RECENT")
                .font(Typo.section)
                .tracking(Typo.sectionTracking)
                .foregroundStyle(Palette.secondary)
            Spacer(minLength: 0)
            if !model.recents.isEmpty {
                ActionText(title: "clear", color: Palette.secondary) {
                    onClearRecents()
                }
            }
        }
    }

    @ViewBuilder
    private var recents: some View {
        HStack(spacing: 6) {
            if model.recents.isEmpty {
                Text("Picked colors will appear here.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary.opacity(0.8))
            } else {
                ForEach(model.recents, id: \.self) { color in
                    RecentSwatch(color: color, isSelected: color == model.current) {
                        onChooseColor(color)
                        feedback.flash()
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: 26)
    }

    private func copy(_ text: String?) {
        guard let text else { return }
        onCopy(text)
        feedback.flash()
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
                    .foregroundStyle(
                        color.prefersDarkForeground
                            ? Color.black.opacity(0.72)
                            : Color.white.opacity(0.92)
                    )
            } else {
                Text("no color yet")
                    .font(Typo.small)
                    .foregroundStyle(Palette.secondary)
            }
        }
        .frame(height: 84)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Palette.hairline, lineWidth: 0.5)
        )
        .accessibilityLabel(color.map { "Current color \($0.hex)" } ?? "No color selected")
    }
}

private struct PickButton: View {
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "eyedropper")
                    .font(.system(size: 12, weight: .medium))
                Text("pick from screen")
                    .font(Typo.action)
                Spacer(minLength: 0)
                Text("⌃⌥C")
                    .font(Typo.badge)
                    .foregroundStyle(Palette.secondary)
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
        .help("Pick a color from anywhere on screen (⌃⌥C)")
        .accessibilityLabel("Pick a color from the screen")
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
                .accessibilityLabel("HEX color")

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

private struct CopyRow: View {
    let label: String
    let value: String
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(label)
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .frame(width: 28, alignment: .leading)
                Text(value)
                    .font(Typo.monoSmall)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(Palette.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(hover.isHovering ? Palette.selection : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(value == "—")
        .onHover { hover.isHovering = $0 }
        .help("Copy \(label)")
    }
}

private struct RecentSwatch: View {
    let color: BentoColor
    let isSelected: Bool
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(color.swiftUIColor)
                .frame(width: 25, height: 25)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(
                            isSelected ? Palette.persimmon : Palette.hairline,
                            lineWidth: isSelected ? 1.5 : 0.5
                        )
                )
                .scaleEffect(hover.isHovering ? 1.08 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .help("Copy \(color.hex)")
        .accessibilityLabel("Recent color \(color.hex)")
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
