import BentoCore
import SwiftUI

struct SettingsPaneView: View {
    @ObservedObject var settings: SettingsStore
    let loginItem: LoginItemModel?
    let updater: UpdaterSettingsModel?
    @ObservedObject var notifications: NotificationService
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
                    notifications: notifications
                )
                .padding(.trailing, 2)
                .padding(.bottom, 4)
            }
            .id(settings.activeSettingsTab)
            .frame(maxHeight: .infinity)
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(16)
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
                SettingsTabButton(
                    title: tab.title,
                    isSelected: settings.activeSettingsTab == tab
                ) {
                    settings.activeSettingsTab = tab
                }
            }
            Spacer(minLength: 0)
        }
    }
}

private struct SettingsTabButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(
                        isSelected
                            ? Palette.persimmon
                            : (hover.isHovering ? Palette.ink : Palette.secondary)
                    )
                Rectangle()
                    .fill(isSelected ? Palette.persimmon : Color.clear)
                    .frame(height: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .accessibilityLabel("\(title.capitalized) settings tab")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
