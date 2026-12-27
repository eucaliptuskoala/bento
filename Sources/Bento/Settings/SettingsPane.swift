import BentoCore
import SwiftUI

struct SettingsPaneView: View {
    @ObservedObject var settings: SettingsStore
    let loginItem: LoginItemModel?
    let updater: UpdaterSettingsModel?
    @ObservedObject var notifications: NotificationService
    var onOpenSetup: () -> Void = {}
    var onResetBento: () -> Void = {}
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                SectionHeader("SETTINGS")
                Spacer(minLength: 0)
                ActionText(title: "back", color: Palette.secondary) {
                    onBack()
                }
            }

            Spacer().frame(height: 10)
            SettingsTabBar(settings: settings)
            Hairline()
            Spacer().frame(height: 14)

            ScrollView(.vertical, showsIndicators: true) {
                SettingsView(
                    settings: settings,
                    loginItem: loginItem,
                    updater: updater,
                    notifications: notifications,
                    onOpenSetup: onOpenSetup,
                    onResetBento: onResetBento
                )
                .padding(.trailing, 2)
                .padding(.bottom, 4)
            }
            .id(settings.activeSettingsTab)
            .frame(maxHeight: .infinity)
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(PanelMetrics.padding)
        .frame(
            width: PanelMetrics.width,
            height: PanelMetrics.settingsHeight,
            alignment: .topLeading
        )
        .background(BentoSurface())
    }
}

private struct SettingsTabBar: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        HStack(spacing: 18) {
            ForEach(SettingsTab.allCases) { tab in
                PaneTabButton(
                    title: tab.title,
                    accessibilityLabel: L10n.format(
                        "settingsTabLabel",
                        L10n.t(tab.title)
                    ),
                    isSelected: settings.activeSettingsTab == tab
                ) {
                    settings.activeSettingsTab = tab
                }
            }
            Spacer(minLength: 0)
        }
    }
}
