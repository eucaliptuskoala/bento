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

    var body: some View {
        switch settings.activeSettingsTab {
        case .system:
            VStack(alignment: .leading, spacing: 20) {
                GeneralSettingsSection(settings: settings, loginItem: loginItem)

                Hairline()
                ModulesSettingsSection(settings: settings)

                Hairline()
                HotKeysSettingsSection(settings: settings)

                Hairline()
                LanguageSettingsSection(defaults: settings.defaults)

                if notifications.isDenied {
                    NotificationDeniedHint(notifications: notifications)
                }

                if let updater {
                    Hairline()
                    UpdatesSettingsSection(updater: updater)
                }

                Hairline()
                SetupSettingsSection(onOpenSetup: onOpenSetup)

                Hairline()
                ResetSettingsSection(onResetBento: onResetBento)
            }
        case .appearance:
            AppearanceSection(settings: settings)
        case .focusTimer:
            VStack(alignment: .leading, spacing: 20) {
                FocusPresetsSection(settings: settings)
                Hairline()
                BreaksSection(settings: settings)
                Hairline()
                SoundSection(settings: settings)
            }
        }
    }
}

private struct GeneralSettingsSection: View {
    @ObservedObject var settings: SettingsStore
    let loginItem: LoginItemModel?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("STARTUP")
            Spacer().frame(height: 10)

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
                    VStack(alignment: .leading, spacing: 6) {
                        Text("macOS needs approval in System Settings → General → Login Items.")
                            .font(Typo.caption)
                            .foregroundStyle(Palette.secondary)
                        ActionText(title: "open login items", color: Palette.persimmon) {
                            loginItem.openSystemSettings()
                        }
                    }
                    .padding(.top, 8)
                }

                if let error = loginItem.lastError {
                    Text(error)
                        .font(Typo.caption)
                        .foregroundStyle(Palette.persimmon)
                        .padding(.top, 8)
                }

                Spacer().frame(height: 12)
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

private struct ModulesSettingsSection: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("MODULES")
            Spacer().frame(height: 10)

            VStack(alignment: .leading, spacing: 10) {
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
                        .tint(Palette.persimmon)
                        .disabled(isOnlyEnabled(feature))
                        .accessibilityLabel(L10n.format(
                            "featureToggleLabel",
                            L10n.t(feature.title)
                        ))
                    }
                }
            }

            Spacer().frame(height: 8)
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

private struct HotKeysSettingsSection: View {
    @ObservedObject var settings: SettingsStore
    @StateObject private var recorder = HotKeyRecorderController()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("HOTKEYS")
            Spacer().frame(height: 10)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(HotKeyAction.allCases) { action in
                    HotKeyRecorderRow(
                        action: action,
                        settings: settings,
                        recorder: recorder
                    )
                }
            }

            Spacer().frame(height: 8)
            Text("Shortcuts work system-wide. Delete clears a shortcut while recording.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)

            Spacer().frame(height: 10)
            ActionText(title: "reset to defaults", color: Palette.persimmon) {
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
                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.t(action.title))
                        .font(Typo.body)
                        .foregroundStyle(isAvailable ? Palette.ink : Palette.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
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
                                ? Palette.persimmon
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
                                        ? Palette.persimmon.opacity(0.6)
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
                    .foregroundStyle(Palette.persimmon)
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

private struct SetupSettingsSection: View {
    let onOpenSetup: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("SETUP")
            Spacer().frame(height: 10)

            Text("Choose modules, review shortcuts and allow notifications.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer().frame(height: 10)
            ActionText(title: "open setup", color: Palette.persimmon) {
                onOpenSetup()
            }
        }
    }
}

private struct ResetSettingsSection: View {
    let onResetBento: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("RESET")
            Spacer().frame(height: 10)

            Text("Clears settings, colors and shortcuts, turns off launch at login and stops timers.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer().frame(height: 10)
            ActionText(title: "Reset Bento…", color: Palette.persimmon) {
                onResetBento()
            }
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
            Spacer().frame(height: 10)

            HStack(spacing: 8) {
                ForEach(AppLanguage.allCases) { option in
                    Chip(
                        title: option.title,
                        isSelected: language.language == option
                    ) {
                        language.select(option)
                    }
                }
            }

            Text("Changes apply after Bento relaunches.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }
}

private struct AppearanceSection: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("STYLE")
                Spacer().frame(height: 10)

                HStack(spacing: 8) {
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

                Text(settings.appearance == .native
                    ? "Follows the macOS appearance."
                    : "Uses the theme below.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary.opacity(0.8))
                    .padding(.top, 8)

                if settings.appearance == .native {
                    Spacer().frame(height: 12)
                    glassDarkeningSlider
                }
            }

            if settings.appearance == .bento {
                Hairline()

                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader("THEME")
                    Spacer().frame(height: 10)

                    HStack(spacing: 8) {
                        ForEach(ThemeMode.allCases) { mode in
                            Chip(
                                title: mode.title,
                                isSelected: settings.theme == mode
                            ) {
                                settings.theme = mode
                            }
                            .accessibilityLabel(L10n.format("%@ theme", mode.title))
                        }
                    }

                    Text("System follows macOS. Light and dark apply to the Bento style.")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.secondary.opacity(0.8))
                        .padding(.top, 8)
                }
            }
        }
    }

    private var glassDarkeningSlider: some View {
        VStack(alignment: .leading, spacing: 6) {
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
            .tint(Palette.persimmon)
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

private struct FocusPresetsSection: View {
    @ObservedObject var settings: SettingsStore

    private var activeSlot: Int {
        min(max(settings.activePresetSlot, 0), 2)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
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
            Spacer().frame(height: 10)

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

            Spacer().frame(height: 12)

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
                        ? (hover.isHovering ? Palette.persimmon : Palette.secondary)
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

private struct NotificationDeniedHint: View {
    @ObservedObject var notifications: NotificationService

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "bell.slash")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Palette.persimmon)
                Text("Notifications are off")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.ink)
            }

            Text("Bento will show USB and timer messages inside the panel instead.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ActionText(title: "open notification settings", color: Palette.persimmon) {
                notifications.openSystemSettings()
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Palette.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Palette.hairline, lineWidth: 0.5)
        )
    }
}

private struct SoundSection: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("SOUND")
            Spacer().frame(height: 10)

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
                .padding(.top, 10)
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
}

private struct UpdatesSettingsSection: View {
    @ObservedObject var updater: UpdaterSettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("UPDATES")
            Spacer().frame(height: 10)

            SettingsToggleRow(
                title: "Check for updates automatically",
                isOn: Binding(
                    get: { updater.automaticallyChecksForUpdates },
                    set: { updater.setAutomaticallyChecksForUpdates($0) }
                ),
                accessibilityLabel: "Check for updates automatically"
            )

            Spacer().frame(height: 10)

            HStack(spacing: 12) {
                Button("check now") {
                    updater.checkForUpdates()
                }
                .buttonStyle(.plain)
                .font(Typo.action)
                .foregroundStyle(
                    updater.canCheckForUpdates ? Palette.persimmon : Palette.secondary
                )
                .disabled(!updater.canCheckForUpdates)
                .accessibilityLabel(L10n.t("Check for updates now"))

                Spacer(minLength: 0)
            }

            Spacer().frame(height: 6)

            Text(lastCheckedText)
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)

            Spacer().frame(height: 4)

            Text(versionText)
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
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

    private var versionText: String {
        let version = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? L10n.t("development")
        let build = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleVersion"
        ) as? String ?? "—"
        return "Bento \(version) (\(build))"
    }
}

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
                .tint(Palette.persimmon)
                .accessibilityLabel(L10n.t(accessibilityLabel))
        }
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
        isSelected ? Palette.persimmon.opacity(0.55) : Palette.hairline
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
        .accessibilityLabel(L10n.format(
            "Preset %1$lld, %2$lld minutes",
            index + 1,
            value
        ))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
