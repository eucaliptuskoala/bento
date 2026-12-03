import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("APPEARANCE")
            Spacer().frame(height: 10)

            HStack(spacing: 8) {
                ForEach(AppearanceMode.allCases) { mode in
                    Chip(
                        title: mode.title.lowercased(),
                        isSelected: settings.appearance == mode
                    ) {
                        settings.appearance = mode
                    }
                }
            }

            Spacer().frame(height: 20)
            Hairline()
            Spacer().frame(height: 20)

            SectionHeader("FOCUS PRESETS")
            Spacer().frame(height: 8)

            VStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { index in
                    presetRow(index)
                }
            }

            Spacer().frame(height: 16)
            Hairline()
            Spacer().frame(height: 20)

            SectionHeader("SOUND")
            Spacer().frame(height: 10)

            HStack(spacing: 12) {
                soundMenu
                ActionText(title: "play", color: Palette.secondary) {
                    NotificationService.shared.playChime(soundName: settings.completionSound)
                }
                Spacer(minLength: 0)
            }

            Text("Plays when a focus session ends.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .padding(.top, 10)

            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(width: 344, height: 368, alignment: .topLeading)
        .background(Palette.paper)
    }

    private var soundMenu: some View {
        Menu(settings.completionSound) {
            ForEach(SettingsStore.availableSoundNames, id: \.self) { name in
                Button(name) {
                    settings.completionSound = name
                }
            }
        }
        .font(Typo.body)
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: 150, height: 26)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Palette.card)
        )
        .overlay(alignment: .trailing) {
            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(Palette.secondary)
                .padding(.trailing, 9)
                .allowsHitTesting(false)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Palette.hairline, lineWidth: 0.5)
        )
        .fixedSize()
    }

    private func presetRow(_ index: Int) -> some View {
        HStack(spacing: 10) {
            Text("Preset \(index + 1)")
                .font(Typo.body)
                .foregroundStyle(Palette.ink)

            Spacer(minLength: 0)

            StepButton(symbol: "minus") {
                adjustPreset(index, by: -1)
            }

            Text("\(presetValue(index)) min")
                .font(Typo.monoSmall)
                .foregroundStyle(Palette.secondary)
                .frame(width: 52, alignment: .center)

            StepButton(symbol: "plus") {
                adjustPreset(index, by: 1)
            }
        }
        .frame(height: 30)
    }

    private func presetValue(_ index: Int) -> Int {
        guard settings.focusPresets.indices.contains(index) else {
            return SettingsStore.defaultPresets[index]
        }
        return settings.focusPresets[index]
    }

    private func adjustPreset(_ index: Int, by delta: Int) {
        var presets = settings.focusPresets
        guard presets.indices.contains(index) else { return }
        presets[index] = SettingsStore.clampedPreset(presets[index] + delta)
        settings.focusPresets = presets
    }
}

private struct StepButton: View {
    let symbol: String
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(hover.isHovering ? Palette.ink : Palette.secondary)
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(hover.isHovering ? Palette.selection : Palette.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Palette.hairline, lineWidth: 0.5)
                )
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
    }
}
