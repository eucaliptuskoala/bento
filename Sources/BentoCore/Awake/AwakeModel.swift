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
    public private(set) var manualTotal: TimeInterval = 0
    public private(set) var manualIsScheduled = false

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

    public var isScheduled: Bool {
        manualIsScheduled
    }

    public var source: Source {
        manualActive ? .manual : .focus
    }

    public var progress: Double {
        guard isOn else { return 0 }
        if manualInfinite { return 1 }
        guard manualDeadline != nil, manualTotal > 0 else {
            return focusActive ? 1 : 0
        }
        return min(max(remaining / manualTotal, 0), 1)
    }

    public var statusText: String {
        guard isOn else { return L10n.t("off") }
        if manualInfinite { return "∞" }
        if let manualDeadline {
            let time = manualDeadline.formatted(date: .omitted, time: .shortened)
            if manualIsScheduled, Calendar.current.isDateInTomorrow(manualDeadline) {
                return L10n.format("until tomorrow %@", time)
            }
            return L10n.format("until %@", time)
        }
        return L10n.t("Focus session")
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
        let clamped = min(max(minutes, 1), 24 * 60)
        durationMinutes = clamped
        manualInfinite = false
        manualIsScheduled = false
        manualTotal = Double(clamped * 60)
        manualDeadline = now.addingTimeInterval(manualTotal)
        remaining = manualTotal
        syncAssertion()
        startTicking()
    }

    /// Keeps the Mac awake until the next occurrence of the selected time.
    public func setUntil(_ date: Date) {
        setUntil(date, at: Date())
    }

    func setUntil(_ date: Date, at now: Date) {
        var target = date
        if target <= now {
            target = Calendar.current.date(byAdding: .day, value: 1, to: target)
                ?? target.addingTimeInterval(24 * 60 * 60)
        }

        let interval = max(1, target.timeIntervalSince(now))
        manualDeadline = target
        manualInfinite = false
        manualIsScheduled = true
        manualTotal = interval
        remaining = interval
        syncAssertion()
        startTicking()
    }

    public func setInfinite() {
        setInfinite(at: Date())
    }

    func setInfinite(at now: Date) {
        manualInfinite = true
        manualIsScheduled = false
        manualDeadline = nil
        manualTotal = 0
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
        manualIsScheduled = false
        manualTotal = 0
        remaining = 0
        syncAssertion()
        startTicking()
    }

    public func setFocusActive(_ active: Bool) {
        focusActive = active
        syncAssertion()
    }

    /// Stops any active session, releases the assertion and restores the
    /// first-run awake duration.
    public func reset() {
        manualDeadline = nil
        manualInfinite = false
        manualIsScheduled = false
        manualTotal = 0
        remaining = 0
        focusActive = false
        durationMinutes = 30
        syncAssertion()
        startTicking()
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
