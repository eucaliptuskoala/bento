import BentoCore
import SwiftUI

struct AwakeSection: View {
    let awake: AwakeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("AWAKE", trailing: awake.isOn ? awake.statusText : nil)

            HStack(spacing: 12) {
                Button {
                    awake.toggle()
                } label: {
                    ZStack {
                        Circle()
                            .stroke(Palette.hairline, lineWidth: 1)

                        if awake.isOn {
                            Circle()
                                .fill(Palette.matcha.opacity(0.1))
                            Circle()
                                .trim(from: 0, to: awake.progress)
                                .stroke(
                                    Palette.matcha,
                                    style: StrokeStyle(lineWidth: 2, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                        }

                        Image(systemName: "cup.and.saucer")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(awake.isOn ? Palette.matcha : Palette.secondary)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(awake.isOn ? "Stop keeping the Mac awake" : "Keep the Mac awake")

                HStack(spacing: 6) {
                    ForEach(AwakeModel.presets, id: \.self) { minutes in
                        Chip(
                            title: label(for: minutes),
                            isSelected: awake.manualActive && !awake.isInfinite && awake.durationMinutes == minutes
                        ) {
                            awake.setDuration(minutes)
                        }
                    }

                    Chip(
                        title: "∞",
                        isSelected: awake.manualActive && awake.isInfinite
                    ) {
                        awake.setInfinite()
                    }
                }

                Spacer(minLength: 0)
            }
        }
    }

    private func label(for minutes: Int) -> String {
        minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h"
    }
}
