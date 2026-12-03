import Foundation
import Observation

@MainActor
@Observable
final class PomodoroEngine {
    enum Phase {
        case focus
        case breakTime
    }

    var phase: Phase = .focus
    var focusMinutes: Int = 25
    var breakMinutes: Int = 5
    var remaining: TimeInterval = 25 * 60
    var isRunning = false
    var cyclesCompleted = 0
    var onSessionStateChange: (@MainActor () -> Void)?
    var onPhaseFinished: (@MainActor (Phase) -> Void)?

    private var deadline: Date?
    private var tickTask: Task<Void, Never>?

    var totalSeconds: TimeInterval {
        Double((phase == .focus ? focusMinutes : breakMinutes) * 60)
    }

    var elapsedFraction: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(max(1 - remaining / totalSeconds, 0), 1)
    }

    var isPaused: Bool {
        !isRunning && remaining > 0 && remaining < totalSeconds
    }

    var timeText: String {
        Self.format(remaining)
    }

    func setDuration(minutes: Int) {
        guard !isRunning && !isPaused else { return }
        let clamped = min(max(minutes, 5), 120)
        focusMinutes = clamped
        phase = .focus
        remaining = Double(clamped * 60)
    }

    func toggle() {
        if isRunning {
            pause()
        } else {
            start()
        }
    }

    func start() {
        guard remaining > 0 else {
            remaining = totalSeconds
            start()
            return
        }
        isRunning = true
        deadline = Date().addingTimeInterval(remaining)
        startTicking()
        notifyStateChange()
    }

    func pause() {
        remaining = max(0, deadline?.timeIntervalSinceNow ?? remaining)
        isRunning = false
        deadline = nil
        tickTask?.cancel()
        tickTask = nil
        notifyStateChange()
    }

    func reset() {
        tickTask?.cancel()
        tickTask = nil
        isRunning = false
        deadline = nil
        phase = .focus
        remaining = Double(focusMinutes * 60)
        notifyStateChange()
    }

    func resetCycles() {
        cyclesCompleted = 0
    }

    func restartPhase() {
        tickTask?.cancel()
        tickTask = nil
        isRunning = false
        deadline = nil
        remaining = totalSeconds
        start()
    }

    func skipPhase() {
        completePhase(notified: false)
    }

    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 200_000_000)
                guard !Task.isCancelled else { break }
                self?.tick()
            }
        }
    }

    private func tick() {
        guard isRunning, let deadline else { return }
        remaining = max(0, deadline.timeIntervalSinceNow)
        if remaining <= 0 {
            completePhase()
        }
    }

    private func completePhase(notified: Bool = true) {
        tickTask?.cancel()
        tickTask = nil
        deadline = nil
        let finishedPhase = phase

        switch phase {
        case .focus:
            cyclesCompleted += 1
            phase = .breakTime
            remaining = Double(breakMinutes * 60)
            start()
        case .breakTime:
            phase = .focus
            remaining = Double(focusMinutes * 60)
            isRunning = false
            notifyStateChange()
        }

        if notified {
            onPhaseFinished?(finishedPhase)
        }
    }

    private func notifyStateChange() {
        onSessionStateChange?()
    }

    static func format(_ time: TimeInterval) -> String {
        let seconds = max(0, Int(ceil(time)))
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60)
        }
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
