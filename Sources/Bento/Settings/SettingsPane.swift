import BentoCore
import SwiftUI

struct SettingsPaneView: View {
    @ObservedObject var settings: SettingsStore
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

            SettingsView(settings: settings)

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(
            width: PanelMetrics.width,
            height: PanelMetrics.settingsHeight,
            alignment: .topLeading
        )
        .background(Palette.paper)
    }
}
