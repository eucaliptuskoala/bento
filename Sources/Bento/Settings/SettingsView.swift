import AppKit
import BentoCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: SettingsStore
    let loginItem: LoginItemModel?
    let updater: UpdaterSettingsModel?
    @ObservedObject var notifications: NotificationService
    var onOpenSetup: () -> Void = {}
    var onResetBento: () -> Void = {}

    @ViewBuilder
    var body: some View {
        switch settings.activeSettingsPage {
        case .overview:
            SettingsOverviewView(settings: settings)
        case .appearance:
            AppearanceSettingsPage(settings: settings)
        case .focusBreaks:
            FocusBreaksSettingsPage(settings: settings)
        case .modules:
            ModulesSettingsPage(settings: settings)
        case .shortcuts:
            ShortcutsSettingsPage(settings: settings)
        case .system:
            SystemSettingsPage(
                settings: settings,
                loginItem: loginItem,
                updater: updater,
                notifications: notifications
            )
        case .aboutReset:
            AboutResetSettingsPage(
                onOpenSetup: onOpenSetup,
                onResetBento: onResetBento
            )
        }
    }
}

// MARK: - Appearance

private struct AppearanceSettingsPage: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("STYLE")
                Spacer().frame(height: 7)

                HStack(spacing: 6) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Chip(
                            title: mode.title.lowercased(),
                            isSelected: settings.appearance == mode
                        ) {
                            settings.appearance = mode
                        }
                        .accessibilityLabel(L10n.format("%@ appearance", mode.title))
                    }
                }

                Spacer().frame(height: 4)

                Text(settings.appearance == .native
                    ? "Follows the macOS appearance."
                    : "Uses the theme below.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary.opacity(0.8))
            }

            if settings.appearance == .native {
                GlassDarkeningControl(settings: settings)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader("THEME")
                    Spacer().frame(height: 7)

                    HStack(spacing: 6) {
                        ForEach(ThemeMode.allCases) { mode in
                            Chip(
                                title: mode.title,
                                isSelected: settings.theme == mode
                            ) {
                                settings.theme = mode
                            }
                            .accessibilityLabel(L10n.format("%@ theme", L10n.t(mode.title)))
                        }
                    }

                    Spacer().frame(height: 4)

                    Text("System follows macOS. Light and dark apply to the Bento style.")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.secondary.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }

                ThemePresetsSection(settings: settings)
            }
        }
    }
}

private struct GlassDarkeningControl: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("GLASS DARKENING")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                Spacer(minLength: 8)
                Text("\(Int((settings.glassDarkening * 100).rounded()))%")
                    .font(Typo.monoSmall)
                    .foregroundStyle(Palette.secondary)
            }

            Slider(
                value: Binding(
                    get: { settings.glassDarkening },
                    set: { settings.glassDarkening = $0 }
                ),
                in: 0...1
            )
            .controlSize(.small)
            .tint(Palette.accent)
            .accessibilityLabel(L10n.t("Glass darkening"))
            .accessibilityValue(L10n.format(
                "%lld percent",
                Int((settings.glassDarkening * 100).rounded())
            ))

            HStack {
                Text("clear")
                Spacer()
                Text("darker")
            }
            .font(Typo.caption)
            .foregroundStyle(Palette.secondary.opacity(0.7))
        }
    }
}

private struct ThemePresetsSection: View {
    @ObservedObject var settings: SettingsStore

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 6),
        count: 4
    )

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("PRESETS", trailing: "light + dark")
            Spacer().frame(height: 7)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(ThemePreset.allCases) { preset in
                    ThemePresetCell(
                        preset: preset,
                        isSelected: settings.themePreset == preset
                    ) {
                        settings.themePreset = preset
                    }
                }
            }
        }
    }
}

private struct ThemePresetCell: View {
    let preset: ThemePreset
    let isSelected: Bool
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ThemePresetPreview(preset: preset, height: 26)
                Text(preset.title)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Palette.ink : Palette.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(5)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(cellBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(
                        isSelected ? Palette.accent : Color.clear,
                        lineWidth: 1
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .accessibilityLabel(L10n.format("Theme preset %@", preset.title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var cellBackground: Color {
        if isSelected {
            return Palette.selection
        }
        return hover.isHovering ? Palette.selection.opacity(0.6) : .clear
    }
}

// MARK: - Focus & Breaks

private struct FocusBreaksSettingsPage: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            FocusPresetsSection(settings: settings)
            BreaksSection(settings: settings)
            SoundSection(settings: settings)
        }
        .padding(.bottom, 14)
    }
}

private struct FocusPresetsSection: View {
    @ObservedObject var settings: SettingsStore

    private var activeSlot: Int {
        min(max(settings.activePresetSlot, 0), 2)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("FOCUS PRESETS", trailing: "1–120 min")
            Spacer().frame(height: 8)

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

private struct BreaksSection: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("BREAKS", trailing: "short + long")
            Spacer().frame(height: 8)

            NumberStepperRow(
                title: "short break",
                value: settings.breakMinutes,
                unit: "min",
                range: SettingsStore.minBreakMinutes...SettingsStore.maxBreakMinutes
            ) { minutes in
                settings.breakMinutes = minutes
            }

            Spacer().frame(height: 8)

            NumberStepperRow(
                title: "long break",
                value: settings.longBreakMinutes,
                unit: "min",
                range: settings.breakMinutes...SettingsStore.maxLongBreakMinutes
            ) { minutes in
                settings.longBreakMinutes = minutes
            }

            Spacer().frame(height: 8)

            NumberStepperRow(
                title: "long break every",
                value: settings.longBreakEvery,
                unit: L10n.count("cyclesUnit", settings.longBreakEvery),
                range: SettingsStore.minLongBreakEvery...SettingsStore.maxLongBreakEvery
            ) { cycles in
                settings.longBreakEvery = cycles
            }

            Spacer().frame(height: 10)

            SettingsToggleRow(
                title: "Auto-start focus after break",
                isOn: $settings.autoStartFocus,
                accessibilityLabel: "Start the next focus session automatically after a break"
            )
        }
    }
}

private struct NumberStepperRow: View {
    let title: String
    let value: Int
    let unit: String
    let range: ClosedRange<Int>
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(L10n.t(title))
                .font(Typo.body)
                .foregroundStyle(Palette.ink)

            Spacer(minLength: 8)

            StepButton(
                symbol: "minus",
                enabled: value > range.lowerBound,
                accessibilityLabel: L10n.format("Decrease %@", L10n.t(title))
            ) {
                onChange(max(value - 1, range.lowerBound))
            }

            Text("\(value)")
                .font(Typo.monoSmall)
                .foregroundStyle(Palette.ink)
                .frame(minWidth: 22)
                .multilineTextAlignment(.trailing)

            Text(L10n.t(unit))
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)
                .frame(width: unit == "min" ? 22 : 38, alignment: .leading)

            StepButton(
                symbol: "plus",
                enabled: value < range.upperBound,
                accessibilityLabel: L10n.format("Increase %@", L10n.t(title))
            ) {
                onChange(min(value + 1, range.upperBound))
            }
        }
        .frame(height: 24)
    }
}

private struct StepButton: View {
    let symbol: String
    let enabled: Bool
    let accessibilityLabel: String
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(
                    enabled
                        ? (hover.isHovering ? Palette.accent : Palette.secondary)
                        : Palette.hairline
                )
                .frame(width: 20, height: 20)
                .background(
                    Circle().fill(
                        enabled && hover.isHovering ? Palette.selection : Color.clear
                    )
                )
                .overlay(
                    Circle().stroke(Palette.hairline, lineWidth: 0.5)
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hover.isHovering = $0 }
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct SoundSection: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("SOUND")
            Spacer().frame(height: 8)

            HStack(spacing: 12) {
                soundMenu
                ActionText(title: "play", color: Palette.secondary) {
                    NotificationService.shared.playChime(
                        soundName: settings.completionSound
                    )
                }
                Spacer(minLength: 0)
            }

            Text("Plays when a focus session ends.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .padding(.top, 6)
        }
    }

    private var soundMenu: some View {
        Menu(L10n.t(settings.completionSound)) {
            ForEach(SettingsStore.availableSoundNames, id: \.self) { name in
                Button(L10n.t(name)) {
                    settings.completionSound = name
                }
            }
        }
        .font(Typo.body)
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: 150, height: 24)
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
}

private struct PresetSlot: View {
    let index: Int
    let value: Int
    let isSelected: Bool
    let action: () -> Void

    @StateObject private var hover = HoverState()

    private var fill: Color {
        if isSelected {
            return Palette.card
        }
        if hover.isHovering {
            return Palette.selection
        }
        return .clear
    }

    private var border: Color {
        isSelected ? Palette.accent.opacity(0.55) : Palette.hairline
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text("\(value)")
                    .font(Typo.presetValue)
                    .foregroundStyle(isSelected ? Palette.accent : Palette.ink)
                Text("min")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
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
        .accessibilityLabel(L10n.format(
            "Preset %1$lld, %2$lld minutes",
            index + 1,
            value
        ))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Modules

private struct ModulesSettingsPage: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(AppFeature.allCases) { feature in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.t(feature.title))
                                .font(Typo.body)
                                .foregroundStyle(Palette.ink)
                            Text(L10n.t(feature.summary))
                                .font(Typo.caption)
                                .foregroundStyle(Palette.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 8)

                        Toggle("", isOn: Binding(
                            get: { settings.isFeatureEnabled(feature) },
                            set: { _ = settings.setFeature(feature, enabled: $0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .tint(Palette.accent)
                        .disabled(isOnlyEnabled(feature))
                        .accessibilityLabel(L10n.format(
                            "featureToggleLabel",
                            L10n.t(feature.title)
                        ))
                    }
                }
            }

            Spacer().frame(height: 12)
            Text("At least one module stays on.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func isOnlyEnabled(_ feature: AppFeature) -> Bool {
        settings.isFeatureEnabled(feature) && settings.enabledFeatures.count <= 1
    }
}

// MARK: - Shortcuts

private struct ShortcutsSettingsPage: View {
    @ObservedObject var settings: SettingsStore
    @StateObject private var recorder = HotKeyRecorderController()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(HotKeyAction.allCases) { action in
                    HotKeyRecorderRow(
                        action: action,
                        settings: settings,
                        recorder: recorder
                    )
                }
            }

            Spacer().frame(height: 10)
            Text("Shortcuts work system-wide. Delete clears a shortcut while recording.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)

            Spacer().frame(height: 10)
            ActionText(title: "reset to defaults", color: Palette.accent) {
                recorder.cancel()
                recorder.clearMessage()
                settings.resetHotKeys()
            }
        }
    }
}

private struct HotKeyRecorderRow: View {
    let action: HotKeyAction
    @ObservedObject var settings: SettingsStore
    @ObservedObject var recorder: HotKeyRecorderController

    private var shortcut: HotKeyShortcut? {
        settings.hotKey(for: action)
    }

    private var isAvailable: Bool {
        action.isAvailable(in: settings.enabledFeatures)
    }

    private var isRecording: Bool {
        recorder.isRecording(action)
    }

    private var displayText: String {
        if isRecording {
            return L10n.t("press keys…")
        }
        guard let shortcut else {
            return L10n.t("Not set")
        }
        return HotKeyDisplay.string(for: shortcut)
    }

    private var failureMessage: String? {
        if let message = recorder.message(for: action) {
            return message
        }
        if settings.hotKeyRegistrationFailures.contains(action) {
            return L10n.t("macOS could not register this shortcut. Another app may be using it.")
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t(action.title))
                        .font(Typo.body)
                        .foregroundStyle(isAvailable ? Palette.ink : Palette.secondary)
                        .lineLimit(2)
                    if let feature = action.requiredFeature,
                       !settings.isFeatureEnabled(feature) {
                        Text(L10n.format("featureOffNote", L10n.t(feature.title)))
                            .font(Typo.caption)
                            .foregroundStyle(Palette.secondary.opacity(0.8))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)

                if shortcut != nil {
                    ActionText(
                        title: "clear shortcut",
                        color: isAvailable ? Palette.secondary : Palette.secondary.opacity(0.35)
                    ) {
                        recorder.clearShortcut(for: action, settings: settings)
                    }
                    .fixedSize()
                    .disabled(!isAvailable)
                    .help(L10n.format(
                        "Clear shortcut for %@",
                        L10n.t(action.title)
                    ))
                    .accessibilityLabel(L10n.format(
                        "Clear shortcut for %@",
                        L10n.t(action.title)
                    ))
                }

                Button {
                    recorder.toggle(action: action, settings: settings)
                } label: {
                    Text(displayText)
                        .font(Typo.monoSmall)
                        .foregroundStyle(
                            isRecording
                                ? Palette.accent
                                : (shortcut == nil || !isAvailable ? Palette.secondary : Palette.ink)
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 92, height: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(
                                    isRecording
                                        ? Palette.selection
                                        : Palette.card
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .stroke(
                                    isRecording
                                        ? Palette.accent.opacity(0.6)
                                        : Palette.hairline,
                                    lineWidth: 0.5
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!isAvailable && !isRecording)
                .help(L10n.format("Record shortcut for %@", L10n.t(action.title)))
                .accessibilityLabel(L10n.format(
                    "Record shortcut for %@",
                    L10n.t(action.title)
                ))
                .accessibilityValue(displayText)
            }

            if let failureMessage {
                Text(failureMessage)
                    .font(Typo.caption)
                    .foregroundStyle(Palette.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: settings.hotKeyBindings) { _, _ in
            recorder.clearMessage()
        }
        .onDisappear {
            if isRecording {
                recorder.cancel()
            }
        }
    }
}

// MARK: - System

private struct SystemSettingsPage: View {
    @ObservedObject var settings: SettingsStore
    let loginItem: LoginItemModel?
    let updater: UpdaterSettingsModel?
    @ObservedObject var notifications: NotificationService

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            StartupSettingsSection(loginItem: loginItem, settings: settings)
            LanguageSettingsSection(defaults: settings.defaults)
            if notifications.isDenied {
                NotificationDeniedHint(notifications: notifications)
            }
            if let updater {
                UpdatesSettingsSection(updater: updater)
            }
        }
    }
}

private struct StartupSettingsSection: View {
    let loginItem: LoginItemModel?
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("STARTUP")
            Spacer().frame(height: 3)

            if let loginItem {
                SettingsToggleRow(
                    title: "Launch at login",
                    isOn: Binding(
                        get: { loginItem.isEnabled },
                        set: { loginItem.setEnabled($0) }
                    ),
                    accessibilityLabel: "Launch Bento at login"
                )

                if loginItem.needsApproval {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("macOS needs approval in System Settings → General → Login Items.")
                            .font(Typo.caption)
                            .foregroundStyle(Palette.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        ActionText(title: "open", color: Palette.accent) {
                            loginItem.openSystemSettings()
                        }
                        .fixedSize()
                        .accessibilityLabel(L10n.t("open login items"))
                    }
                    .padding(.top, 2)
                } else if let error = loginItem.lastError {
                    Text(error)
                        .font(Typo.caption)
                        .foregroundStyle(Palette.accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 3)
                }

                Spacer().frame(height: 4)
            }

            SettingsToggleRow(
                title: "Show panel on launch",
                isOn: $settings.showPanelOnLaunch,
                accessibilityLabel: "Show the Bento panel when the app launches"
            )
        }
        .onAppear {
            loginItem?.refresh()
        }
    }
}

private struct LanguageSettingsSection: View {
    @StateObject private var language: LanguageSettingsModel

    init(defaults: UserDefaults) {
        _language = StateObject(wrappedValue: LanguageSettingsModel(defaults: defaults))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("LANGUAGE")
            Spacer().frame(height: 3)

            HStack(spacing: 6) {
                ForEach(AppLanguage.allCases) { option in
                    Chip(
                        title: option.title,
                        isSelected: language.language == option
                    ) {
                        language.select(option)
                    }
                }
            }

            Spacer().frame(height: 3)
            Text("Changes apply after Bento relaunches.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct NotificationDeniedHint: View {
    @ObservedObject var notifications: NotificationService

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Image(systemName: "bell.slash")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Palette.accent)
                Text("Notifications are off")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Spacer(minLength: 4)
                ActionText(title: "open", color: Palette.accent) {
                    notifications.openSystemSettings()
                }
                .fixedSize()
                .accessibilityLabel(L10n.t("open notification settings"))
            }

            Text("USB and timer messages will appear in the panel.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Palette.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Palette.hairline, lineWidth: 0.5)
        )
    }
}

private struct UpdatesSettingsSection: View {
    @ObservedObject var updater: UpdaterSettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("UPDATES")
            Spacer().frame(height: 3)

            SettingsToggleRow(
                title: "Check for updates automatically",
                isOn: Binding(
                    get: { updater.automaticallyChecksForUpdates },
                    set: { updater.setAutomaticallyChecksForUpdates($0) }
                ),
                accessibilityLabel: "Check for updates automatically"
            )

            Spacer().frame(height: 3)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button {
                    updater.checkForUpdates()
                } label: {
                    Text(L10n.t("check now"))
                        .font(Typo.action)
                        .foregroundStyle(
                            updater.canCheckForUpdates ? Palette.accent : Palette.secondary
                        )
                }
                .buttonStyle(.plain)
                .disabled(!updater.canCheckForUpdates)
                .accessibilityLabel(L10n.t("Check for updates now"))

                Spacer(minLength: 4)

                Text(lastCheckedText)
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

    private var lastCheckedText: String {
        guard let date = updater.lastUpdateCheckDate else {
            return L10n.t("never checked")
        }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = L10n.locale
        return L10n.format("last checked %@", formatter.string(from: date))
    }
}

// MARK: - About & Reset

private struct AboutResetSettingsPage: View {
    let onOpenSetup: () -> Void
    let onResetBento: () -> Void

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? L10n.t("development")
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "Bento \(version) (\(build))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("SETUP")
                Spacer().frame(height: 6)

                Text("Choose modules, review shortcuts and allow notifications.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer().frame(height: 6)
                ActionText(title: "open setup", color: Palette.accent) {
                    onOpenSetup()
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("ABOUT")
                Spacer().frame(height: 6)

                Text(versionText)
                    .font(Typo.monoSmall)
                    .foregroundStyle(Palette.ink)
            }

            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("RESET")
                Spacer().frame(height: 6)

                Text("Clears settings, colors and shortcuts, turns off launch at login and stops timers.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer().frame(height: 6)
                ActionText(title: "Reset Bento…", color: Palette.accent) {
                    onResetBento()
                }
            }
        }
    }
}

// MARK: - Shared rows

private struct SettingsToggleRow: View {
    let title: String
    let isOn: Binding<Bool>
    let accessibilityLabel: String

    var body: some View {
        HStack(spacing: 12) {
            Text(L10n.t(title))
                .font(Typo.body)
                .foregroundStyle(Palette.ink)
                .accessibilityHidden(true)

            Spacer(minLength: 8)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(Palette.accent)
                .accessibilityLabel(L10n.t(accessibilityLabel))
        }
    }
}
