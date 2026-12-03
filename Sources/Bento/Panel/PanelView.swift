import AppKit
import SwiftUI

struct FooterView: View {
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

            ActionText(title: "quit", color: Palette.secondary) {
                NSApp.terminate(nil)
            }
        }
        .frame(height: 18)
    }
}

struct PanelView: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FocusSection(engine: model.pomodoro)

            Spacer().frame(height: 14)
            Hairline()
            Spacer().frame(height: 14)

            AwakeSection(awake: model.awake)

            Spacer().frame(height: 14)
            Hairline()
            Spacer().frame(height: 14)

            DevicesSection(model: model)

            Spacer(minLength: 10)

            FooterView()
        }
        .padding(16)
        .frame(width: 360, height: 560, alignment: .topLeading)
        .background(Palette.paper)
    }
}
