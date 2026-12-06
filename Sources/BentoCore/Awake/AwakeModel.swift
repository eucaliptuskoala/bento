import Foundation
import Observation

@MainActor
@Observable
public final class AwakeModel {
    public enum Source: Equatable {
        case manual
        case focus
    }

    public var durationMinutes: Int? = 30
    public var remaining: TimeInterval = 0
    public var manualDeadline: Date?
    public var manualInfinite = false
    public var focusActive = false

    public static let presets = [15, 30, 60]

    private let assertion: any SleepAsserting
    private let automaticallyTicks: Bool
    private var tickTask: Task<Void, Never>?

    public init(
        assertion: any SleepAsserting = NoopSleepAssertion(),
        automaticallyTicks: Bool = true
    ) {
        self.assertion = assertion
        self.automaticallyTicks = automaticallyTicks
    }

    public var isOn: Bool {
        focusActive || manualActive
    }

    public var manualActive: Bool {
        manualDeadline != nil || manualInfinite
    }

    public var isInfinite: Bool {
        manualInfinite
    }

    public var source: Source {
        manualActive ? .manual : .focus
    }

    public var progress: Double {
        guard isOn else { return 0 }
        if manualInfinite { return 1 }
        guard manualDeadline != nil, let durationMinutes, durationMinutes > 0 else {
            return focusActive ? 1 : 0
        }
        let total = Double(durationMinutes * 60)
        return min(max(remaining / total, 0), 1)
    }

    public var statusText: String {
        guard isOn else { return "off" }
        if manualInfinite { return "∞" }
        if let manualDeadline {
            return "until " + manualDeadline.formatted(date: .omitted, time: .shortened)
        }
        return "Focus session"
    }

    public var debugAssertionActive: Bool {
        assertion.isActive
    }

    public func toggle() {
        if manualActive {
            turnOffManual()
        } else {
            setDuration(durationMinutes ?? 30)
        }
    }

    public func setDuration(_ minutes: Int) {
        setDuration(minutes, at: Date())
    }

    func setDuration(_ minutes: Int, at now: Date) {
        durationMinutes = minutes
        manualInfinite = false
        manualDeadline = now.addingTimeInterval(Double(minutes * 60))
        remaining = Double(minutes * 60)
        syncAssertion()
        startTicking()
    }

    public func setInfinite() {
        setInfinite(at: Date())
    }

    func setInfinite(at now: Date) {
        manualInfinite = true
        manualDeadline = nil
        remaining = 0
        syncAssertion()
        startTicking()
    }

    public func turnOffManual() {
        turnOffManual(at: Date())
    }

    func turnOffManual(at now: Date) {
        manualDeadline = nil
        manualInfinite = false
        remaining = 0
        syncAssertion()
        startTicking()
    }

    public func setFocusActive(_ active: Bool) {
        focusActive = active
        syncAssertion()
    }

    func advance(to now: Date) {
        guard let manualDeadline else { return }
        remaining = max(0, manualDeadline.timeIntervalSince(now))
        if remaining <= 0 {
            turnOffManual(at: now)
        }
    }

    private func syncAssertion() {
        if isOn {
            assertion.acquire(reason: "Bento - keeping the Mac awake")
        } else {
            assertion.release()
        }
    }

    private func startTicking() {
        tickTask?.cancel()
        tickTask = nil
        guard automaticallyTicks, manualDeadline != nil else { return }

        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard let self, !Task.isCancelled else { return }
                self.tick()
            }
        }
    }

    private func tick() {
        advance(to: Date())
    }

    deinit {
        assertion.release()
    }
}
