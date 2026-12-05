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

            SectionHeader("FOCUS PRESETS", trailing: "1–120 min")
            Spacer().frame(height: 10)

            VStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { index in
                    presetBlock(index)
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

    private func presetBlock(_ index: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Preset \(index + 1)")
                    .font(Typo.body)
                    .foregroundStyle(Palette.ink)

                Spacer(minLength: 0)

                Text("\(presetValue(index)) min")
                    .font(Typo.monoSmall)
                    .foregroundStyle(Palette.secondary)
            }

            TickStrip(
                progress: Double(presetValue(index)) / Double(SettingsStore.maxPresetMinutes),
                isInteractive: true
            ) { minutes in
                setPreset(index, to: minutes)
            }
        }
    }

    private func presetValue(_ index: Int) -> Int {
        guard settings.focusPresets.indices.contains(index) else {
            return SettingsStore.defaultPresets[index]
        }
        return settings.focusPresets[index]
    }

    private func setPreset(_ index: Int, to minutes: Int) {
        var presets = settings.focusPresets
        guard presets.indices.contains(index) else { return }
        let clamped = SettingsStore.clampedPreset(minutes)
        guard presets[index] != clamped else { return }
        presets[index] = clamped
        settings.focusPresets = presets
    }
}
