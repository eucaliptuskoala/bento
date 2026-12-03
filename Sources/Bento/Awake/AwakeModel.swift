import Foundation
import Observation

@MainActor
@Observable
final class AwakeModel {
    enum Source {
        case manual
        case focus
    }

    var durationMinutes: Int? = 30
    var remaining: TimeInterval = 0
    var manualDeadline: Date?
    var manualInfinite = false
    var focusActive = false

    static let presets = [15, 30, 60]

    private let assertion = SleepAssertion()
    private var tickTask: Task<Void, Never>?

    var isOn: Bool {
        focusActive || manualActive
    }

    var manualActive: Bool {
        manualDeadline != nil || manualInfinite
    }

    var isInfinite: Bool {
        manualInfinite
    }

    var source: Source {
        manualActive ? .manual : .focus
    }

    var progress: Double {
        guard isOn else { return 0 }
        if manualInfinite { return 1 }
        guard manualDeadline != nil, let durationMinutes, durationMinutes > 0 else {
            return focusActive ? 1 : 0
        }
        let total = Double(durationMinutes * 60)
        return min(max(remaining / total, 0), 1)
    }

    var statusText: String {
        guard isOn else { return "off" }
        if manualInfinite { return "∞" }
        if let manualDeadline {
            return "until " + manualDeadline.formatted(date: .omitted, time: .shortened)
        }
        return "Focus session"
    }

    func toggle() {
        if manualActive {
            turnOffManual()
        } else {
            setDuration(durationMinutes ?? 30)
        }
    }

    func setDuration(_ minutes: Int) {
        durationMinutes = minutes
        manualInfinite = false
        manualDeadline = Date().addingTimeInterval(Double(minutes * 60))
        remaining = Double(minutes * 60)
        syncAssertion()
        startTicking()
    }

    func setInfinite() {
        manualInfinite = true
        manualDeadline = nil
        remaining = 0
        syncAssertion()
        startTicking()
    }

    func turnOffManual() {
        manualDeadline = nil
        manualInfinite = false
        remaining = 0
        syncAssertion()
        startTicking()
    }

    func setFocusActive(_ active: Bool) {
        focusActive = active
        syncAssertion()
    }

    var debugAssertionActive: Bool {
        assertion.isActive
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
        guard manualDeadline != nil else { return }

        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard let self, !Task.isCancelled else { return }
                self.tick()
            }
        }
    }

    private func tick() {
        guard let manualDeadline else { return }
        remaining = max(0, manualDeadline.timeIntervalSinceNow)
        if remaining <= 0 {
            turnOffManual()
        }
    }

    deinit {
        assertion.release()
    }
}
