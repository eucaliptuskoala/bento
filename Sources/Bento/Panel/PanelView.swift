import AppKit
import BentoCore
import SwiftUI

struct FooterView: View {
    var onOpenSettings: (() -> Void)?
    var onOpenColor: (() -> Void)?

    var body: some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(Palette.persimmon)
                .frame(width: 7, height: 7)

            Text("BENTO")
                .font(.system(size: 9, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(Palette.secondary)

            Spacer()

            HStack(spacing: 4) {
                ActionIcon(systemName: "eyedropper", help: "Color picker") {
                    onOpenColor?()
                }
                ActionIcon(systemName: "gearshape", help: "Settings") {
                    onOpenSettings?()
                }
                ActionIcon(systemName: "power", help: "Quit Bento") {
                    NSApp.terminate(nil)
                }
            }
        }
        .frame(height: 18)
    }
}

struct PanelView: View {
    let model: AppModel
    var onOpenSettings: (() -> Void)?
    var onOpenColor: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FocusSection(engine: model.pomodoro, settings: model.settings)

            Spacer().frame(height: 14)
            Hairline()
            Spacer().frame(height: 14)

            AwakeSection(awake: model.awake)

            Spacer().frame(height: 14)
            Hairline()
            Spacer().frame(height: 14)

            DevicesSection(model: model)

            Spacer(minLength: 10)

            FooterView(
                onOpenSettings: onOpenSettings,
                onOpenColor: onOpenColor
            )
        }
        .padding(16)
        .frame(
            width: PanelMetrics.width,
            height: PanelMetrics.panelHeight(for: model),
            alignment: .topLeading
        )
        .background(BentoSurface())
    }
}
