import BentoCore
import SwiftUI

struct SettingsPaneView: View {
    @ObservedObject var settings: SettingsStore
    let loginItem: LoginItemModel?
    let updater: UpdaterSettingsModel?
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

            Spacer().frame(height: 14)
            Hairline()
            Spacer().frame(height: 14)

            ScrollView(.vertical, showsIndicators: true) {
                SettingsView(
                    settings: settings,
                    loginItem: loginItem,
                    updater: updater
                )
                .padding(.trailing, 2)
                .padding(.bottom, 4)
            }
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
