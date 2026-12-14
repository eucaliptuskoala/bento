import BentoCore
import SwiftUI

struct FocusSection: View {
    let engine: PomodoroEngine
    @ObservedObject var settings: SettingsStore

    private var isActive: Bool {
        engine.isRunning || engine.isPaused
    }

    private var stripProgress: Double {
        isActive
            ? engine.elapsedFraction
            : Double(engine.focusMinutes) / Double(SettingsStore.maxPresetMinutes)
    }

    private var primaryTitle: String {
        if engine.isRunning { return "pause" }
        if engine.isPaused { return "resume" }
        return "start"
    }

    private var cycleTotal: Int {
        max(settings.longBreakEvery, 1)
    }

    private var cycleProgress: Int {
        engine.currentBreakIsLong
            ? cycleTotal
            : engine.cyclesCompleted % cycleTotal
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                engine.phaseTitle,
                trailing: engine.phase == .breakTime
                    ? L10n.format("breakLength", engine.activeBreakMinutes)
                    : nil
            )

            TickStrip(progress: stripProgress, isInteractive: !isActive) { minutes in
                engine.setDuration(minutes: minutes)
            }

            HStack(spacing: 18) {
                if isActive {
                    ActionText(title: "cancel", color: Palette.secondary) {
                        engine.reset()
                    }
                    ActionText(title: "restart", color: Palette.secondary) {
                        engine.restartPhase()
                    }
                    ActionText(title: "extend +5", color: Palette.secondary) {
                        engine.extend(by: 5)
                    }
                    Spacer()
                    phaseMenu
                } else {
                    ForEach(Array(settings.focusPresets.enumerated()), id: \.offset) { _, minutes in
                        ActionText(
                            title: L10n.format("minutesShort", minutes),
                            color: engine.focusMinutes == minutes ? Palette.ink : Palette.secondary
                        ) {
                            engine.setDuration(minutes: minutes)
                        }
                    }
                    Spacer()
                }
            }
            .frame(height: 20)

            HStack(alignment: .bottom, spacing: 10) {
                ActionText(title: primaryTitle, color: Palette.persimmon) {
                    engine.toggle()
                }
                .padding(.bottom, 7)

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    Text(engine.timeText)
                        .font(Typo.timer)
                        .monospacedDigit()
                        .tracking(-0.8)
                        .foregroundStyle(engine.isPaused ? Palette.ink.opacity(0.65) : Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    CycleDots(
                        completed: cycleProgress,
                        total: cycleTotal
                    )
                        .padding(.trailing, 1)
                }
            }
        }
    }

    private var phaseMenu: some View {
        Menu {
            Button("Skip phase") {
                engine.skipPhase()
            }
            Button("Reset cycles") {
                engine.resetCycles()
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.secondary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}
