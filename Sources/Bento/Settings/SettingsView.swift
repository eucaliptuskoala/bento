import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: SettingsStore

    private var activeSlot: Int {
        min(max(settings.activePresetSlot, 0), 2)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("APPEARANCE")
            Spacer().frame(height: 10)

            appearanceControl

            Spacer().frame(height: 20)
            Hairline()
            Spacer().frame(height: 20)

            SectionHeader("FOCUS PRESETS", trailing: "1–120 min")
            Spacer().frame(height: 10)

            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { index in
                    PresetSlot(
                        index: index,
                        value: presetValue(index),
                        isSelected: activeSlot == index
                    ) {
                        settings.activePresetSlot = index
                    }
                }
            }

            Spacer().frame(height: 8)

            TickStrip(
                progress: Double(presetValue(activeSlot)) / Double(SettingsStore.maxPresetMinutes),
                isInteractive: true
            ) { minutes in
                setPreset(activeSlot, to: minutes)
            }

            Spacer().frame(height: 16)
            Hairline()
            Spacer().frame(height: 20)

            SectionHeader("SOUND")
            Spacer().frame(height: 10)

            HStack(spacing: 12) {
                soundControl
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
    }

    @ViewBuilder
    private var appearanceControl: some View {
        if Theme.style == .native {
            Picker("Appearance", selection: $settings.appearance) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: .infinity)
        } else {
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
        }
    }

    @ViewBuilder
    private var soundControl: some View {
        if Theme.style == .native {
            Picker("Completion sound", selection: $settings.completionSound) {
                ForEach(SettingsStore.availableSoundNames, id: \.self) { name in
                    Text(name).tag(name)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(width: 150)
        } else {
            soundMenu
        }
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

private struct PresetSlot: View {
    let index: Int
    let value: Int
    let isSelected: Bool
    let action: () -> Void

    @StateObject private var hover = HoverState()

    private var isNative: Bool {
        Theme.style == .native
    }

    private var fill: Color {
        if isSelected {
            return isNative ? Palette.persimmon.opacity(0.14) : Palette.card
        }
        if hover.isHovering {
            return Palette.selection
        }
        return isNative ? Palette.card : .clear
    }

    private var border: Color {
        guard isSelected else { return Palette.hairline }
        return isNative ? Palette.persimmon : Palette.persimmon.opacity(0.55)
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text("\(value)")
                    .font(Typo.presetValue)
                    .foregroundStyle(isSelected ? Palette.persimmon : Palette.ink)
                Text("min")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(border, lineWidth: isSelected ? 1 : 0.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .accessibilityLabel("Preset \(index + 1), \(value) minutes")
    }
}
