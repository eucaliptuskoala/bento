import BentoCore
import SwiftUI
import UserNotifications

struct SetupView: View {
    static let width: CGFloat = 400
    static let height: CGFloat = 640

    @ObservedObject var settings: SettingsStore
    @ObservedObject var notifications: NotificationService
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer().frame(height: 14)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 14) {
                    modulesSection
                    Hairline()
                    shortcutsSection
                    Hairline()
                    notificationsSection
                }
                .padding(.trailing, 2)
                .padding(.bottom, 4)
            }
            .frame(maxHeight: .infinity)

            Spacer().frame(height: 10)
            Hairline()
            Spacer().frame(height: 8)

            HStack(alignment: .center, spacing: 12) {
                Text("You can reopen this window from Settings or About.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                ActionText(title: "Done", color: Palette.persimmon) {
                    onDone()
                }
            }
        }
        .padding(20)
        .frame(width: Self.width, height: Self.height, alignment: .topLeading)
        .background(surface)
    }

    private var surface: Color {
        switch Theme.style {
        case .native:
            return Color(nsColor: .windowBackgroundColor)
        case .bento:
            return Palette.paper
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(Palette.persimmon)
                    .frame(width: 7, height: 7)
                Text("BENTO")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(Palette.secondary)
            }

            Text("Welcome to Bento")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Palette.ink)

            Text("Choose what Bento should show. You can change this later in Settings.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var modulesSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("MODULES")
            Spacer().frame(height: 10)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(AppFeature.allCases) { feature in
                    HStack(alignment: .top, spacing: 12) {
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

            Spacer().frame(height: 6)
            Text("At least one module stays on.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var shortcutsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("CURRENT SHORTCUTS")
            Spacer().frame(height: 10)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(HotKeyAction.allCases) { action in
                    let isAvailable = action.isAvailable(in: settings.enabledFeatures)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(L10n.t(action.title))
                                .font(Typo.caption)
                                .foregroundStyle(isAvailable ? Palette.ink : Palette.secondary)
                            if let feature = action.requiredFeature,
                               !settings.isFeatureEnabled(feature) {
                                Text(L10n.format(
                                    "featureOffNote",
                                    L10n.t(feature.title)
                                ))
                                .font(Typo.caption)
                                .foregroundStyle(Palette.secondary.opacity(0.8))
                                .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 8)
                        Text(shortcutText(for: action))
                            .font(Typo.monoSmall)
                            .foregroundStyle(
                                settings.hotKey(for: action) == nil || !isAvailable
                                    ? Palette.secondary
                                    : Palette.ink
                            )
                            .lineLimit(1)
                    }
                }
            }

            Spacer().frame(height: 8)
            Text("Change shortcuts later in Settings → hotkeys.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("NOTIFICATIONS")
            Spacer().frame(height: 10)

            Text("Bento can notify you when a focus session ends or a USB device connects. Without permission it shows the same message inside the panel.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer().frame(height: 10)

            if notifications.authorizationStatus == .notDetermined {
                ActionText(title: "Allow notifications", color: Palette.persimmon) {
                    notifications.requestAuthorization()
                }
            } else if notifications.isDenied {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Notifications are off")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.ink)
                    Spacer(minLength: 8)
                    ActionText(title: "open notification settings", color: Palette.persimmon) {
                        notifications.openSystemSettings()
                    }
                }
            } else if NotificationService.canDeliver(notifications.authorizationStatus) {
                HStack(spacing: 6) {
                    Image(systemName: "bell")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Palette.matcha)
                    Text("Notifications are on")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.ink)
                }
            }
        }
    }

    private func isOnlyEnabled(_ feature: AppFeature) -> Bool {
        settings.isFeatureEnabled(feature) && settings.enabledFeatures.count <= 1
    }

    private func shortcutText(for action: HotKeyAction) -> String {
        guard let shortcut = settings.hotKey(for: action) else {
            return L10n.t("Not set")
        }
        return HotKeyDisplay.string(for: shortcut)
    }
}
