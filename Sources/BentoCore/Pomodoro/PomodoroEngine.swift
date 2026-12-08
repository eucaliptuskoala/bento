import Foundation
import Observation

@MainActor
@Observable
public final class PomodoroEngine {
    public enum Phase: Equatable {
        case focus
        case breakTime
    }

    public var phase: Phase = .focus
    public var focusMinutes: Int = 25
    public var breakMinutes: Int = 5
    public var longBreakMinutes: Int = 15
    public var longBreakEvery: Int = 4
    public var autoStartFocus: Bool = false
    public private(set) var activeBreakMinutes: Int = 5
    public private(set) var currentBreakIsLong = false
    public var remaining: TimeInterval = 25 * 60
    public var isRunning = false
    public var cyclesCompleted = 0
    public var onSessionStateChange: (@MainActor () -> Void)?
    public var onPhaseFinished: (@MainActor (Phase) -> Void)?

    private let automaticallyTicks: Bool
    private var deadline: Date?
    private var tickTask: Task<Void, Never>?
    private var phaseTotalSeconds: TimeInterval = 25 * 60

    public init(automaticallyTicks: Bool = true) {
        self.automaticallyTicks = automaticallyTicks
    }

    public var totalSeconds: TimeInterval {
        phaseTotalSeconds > 0 ? phaseTotalSeconds : Double(baseSeconds)
    }

    public var elapsedFraction: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(max(1 - remaining / totalSeconds, 0), 1)
    }

    public var isPaused: Bool {
        !isRunning && remaining > 0 && remaining < totalSeconds
    }

    public var timeText: String {
        Self.format(remaining)
    }

    public var phaseTitle: String {
        switch phase {
        case .focus:
            return "FOCUS"
        case .breakTime:
            return currentBreakIsLong ? "LONG BREAK" : "BREAK"
        }
    }

    private var baseSeconds: Int {
        phase == .focus ? focusMinutes * 60 : activeBreakMinutes * 60
    }

    public func configure(
        breakMinutes: Int,
        longBreakMinutes: Int,
        longBreakEvery: Int,
        autoStartFocus: Bool
    ) {
        self.breakMinutes = min(max(breakMinutes, 1), 60)
        self.longBreakMinutes = min(
            max(longBreakMinutes, self.breakMinutes),
            120
        )
        self.longBreakEvery = min(max(longBreakEvery, 2), 8)
        self.autoStartFocus = autoStartFocus
    }

    public func setDuration(minutes: Int) {
        guard !isRunning && !isPaused else { return }
        let clamped = min(max(minutes, 1), 120)
        focusMinutes = clamped
        phase = .focus
        currentBreakIsLong = false
        remaining = Double(clamped * 60)
        phaseTotalSeconds = remaining
    }

    public func toggle() {
        if isRunning {
            pause()
        } else {
            start()
        }
    }

    public func start() {
        start(at: Date())
    }

    func start(at now: Date) {
        guard remaining > 0 else {
            remaining = totalSeconds
            start(at: now)
            return
        }
        isRunning = true
        deadline = now.addingTimeInterval(remaining)
        startTicking()
        notifyStateChange()
    }

    public func pause() {
        pause(at: Date())
    }

    func pause(at now: Date) {
        remaining = max(0, deadline?.timeIntervalSince(now) ?? remaining)
        isRunning = false
        deadline = nil
        tickTask?.cancel()
        tickTask = nil
        notifyStateChange()
    }

    public func reset() {
        tickTask?.cancel()
        tickTask = nil
        isRunning = false
        deadline = nil
        phase = .focus
        currentBreakIsLong = false
        remaining = Double(focusMinutes * 60)
        phaseTotalSeconds = remaining
        notifyStateChange()
    }

    public func resetCycles() {
        cyclesCompleted = 0
    }

    public func restartPhase() {
        restartPhase(at: Date())
    }

    func restartPhase(at now: Date) {
        tickTask?.cancel()
        tickTask = nil
        isRunning = false
        deadline = nil
        remaining = Double(baseSeconds)
        phaseTotalSeconds = remaining
        start(at: now)
    }

    public func skipPhase() {
        skipPhase(at: Date())
    }

    func skipPhase(at now: Date) {
        completePhase(notified: false, at: now)
    }

    /// Adds time to the current phase. Works while running or paused.
    public func extend(by minutes: Int) {
        guard isRunning || isPaused else { return }
        let clamped = min(max(minutes, 1), 60)
        let seconds = Double(clamped * 60)
        remaining += seconds
        phaseTotalSeconds += seconds
        if isRunning, let deadline {
            self.deadline = deadline.addingTimeInterval(seconds)
        }
        notifyStateChange()
    }

    private func startTicking() {
        guard automaticallyTicks else { return }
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
        advance(to: Date())
    }

    func advance(to now: Date) {
        guard isRunning, let deadline else { return }
        remaining = max(0, deadline.timeIntervalSince(now))
        if remaining <= 0 {
            completePhase(at: now)
        }
    }

    private func completePhase(notified: Bool = true, at now: Date = Date()) {
        tickTask?.cancel()
        tickTask = nil
        deadline = nil
        let finishedPhase = phase

        switch phase {
        case .focus:
            cyclesCompleted += 1
            phase = .breakTime
            currentBreakIsLong = longBreakEvery > 0
                && cyclesCompleted % longBreakEvery == 0
            activeBreakMinutes = currentBreakIsLong
                ? min(max(longBreakMinutes, breakMinutes), 120)
                : breakMinutes
            remaining = Double(activeBreakMinutes * 60)
            phaseTotalSeconds = remaining
            start(at: now)
        case .breakTime:
            phase = .focus
            currentBreakIsLong = false
            remaining = Double(focusMinutes * 60)
            phaseTotalSeconds = remaining
            if autoStartFocus {
                start(at: now)
            } else {
                isRunning = false
                notifyStateChange()
            }
        }

        if notified {
            onPhaseFinished?(finishedPhase)
        }
    }

    private func notifyStateChange() {
        onSessionStateChange?()
    }

    public static func format(_ time: TimeInterval) -> String {
        let seconds = max(0, Int(ceil(time)))
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60)
        }
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
