import BentoCore
import SwiftUI

@MainActor
private final class AwakeUntilEditor: ObservableObject {
    @Published var isPresented = false
    @Published var date = AwakeUntilEditor.defaultDate()

    static func defaultDate() -> Date {
        let calendar = Calendar.current
        let now = Date()
        let minute = calendar.component(.minute, from: now)
        let add = 15 - (minute % 15)
        let base = calendar.date(
            bySetting: .second,
            value: 0,
            of: now.addingTimeInterval(TimeInterval(add * 60))
        ) ?? now.addingTimeInterval(TimeInterval(add * 60))
        return base
    }
}

struct AwakeSection: View {
    let awake: AwakeModel

    @StateObject private var editor = AwakeUntilEditor()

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
                .help(L10n.t(awake.isOn
                    ? "Stop keeping the Mac awake"
                    : "Keep the Mac awake"))

                HStack(spacing: 6) {
                    ForEach(AwakeModel.presets, id: \.self) { minutes in
                        Chip(
                            title: label(for: minutes),
                            isSelected: awake.manualActive
                                && !awake.isInfinite
                                && !awake.isScheduled
                                && awake.durationMinutes == minutes
                        ) {
                            awake.setDuration(minutes)
                        }
                    }

                    Chip(
                        title: "until",
                        isSelected: awake.manualActive && awake.isScheduled
                    ) {
                        editor.date = AwakeUntilEditor.defaultDate()
                        editor.isPresented = true
                    }
                    .popover(isPresented: $editor.isPresented, arrowEdge: .bottom) {
                        editorContent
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

    private var editorContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("STAY AWAKE UNTIL")
                .font(Typo.section)
                .tracking(Typo.sectionTracking)
                .foregroundStyle(Palette.secondary)

            DatePicker(
                "",
                selection: $editor.date,
                displayedComponents: .hourAndMinute
            )
            .datePickerStyle(.field)
            .labelsHidden()
            .accessibilityLabel(L10n.t("Time to keep the Mac awake until"))

            Text("A time that already passed means tomorrow.")
                .font(Typo.caption)
                .foregroundStyle(Palette.secondary.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 14) {
                ActionText(title: "cancel", color: Palette.secondary) {
                    editor.isPresented = false
                }
                Spacer(minLength: 0)
                ActionText(title: "set", color: Palette.persimmon) {
                    awake.setUntil(editor.date)
                    editor.isPresented = false
                }
            }
        }
        .padding(12)
        .frame(width: 210)
    }

    private func label(for minutes: Int) -> String {
        minutes < 60
            ? L10n.format("minutesShort", minutes)
            : L10n.format("hoursShort", minutes / 60)
    }
}
