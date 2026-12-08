import XCTest
@testable import BentoCore

private final class FakeSleepAssertion: SleepAsserting {
    private(set) var active = false
    private(set) var acquireCount = 0
    private(set) var releaseCount = 0

    var isActive: Bool { active }

    @discardableResult
    func acquire(reason: String) -> Bool {
        acquireCount += 1
        active = true
        return true
    }

    func release() {
        releaseCount += 1
        active = false
    }
}

@MainActor
final class AwakeModelTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 2_000_000)

    func testManualDurationAcquiresAndReleasesTheAssertion() {
        let assertion = FakeSleepAssertion()
        let model = AwakeModel(assertion: assertion, automaticallyTicks: false)

        model.setDuration(30, at: start)
        XCTAssertTrue(model.manualActive)
        XCTAssertTrue(model.isOn)
        XCTAssertTrue(assertion.isActive)
        XCTAssertEqual(model.remaining, 1_800)
        XCTAssertEqual(model.progress, 1, accuracy: 0.001)

        model.advance(to: start.addingTimeInterval(900))
        XCTAssertEqual(model.remaining, 900, accuracy: 0.001)
        XCTAssertEqual(model.progress, 0.5, accuracy: 0.001)

        model.advance(to: start.addingTimeInterval(1_801))
        XCTAssertFalse(model.manualActive)
        XCTAssertFalse(model.isOn)
        XCTAssertFalse(assertion.isActive)
        XCTAssertEqual(model.remaining, 0)
    }

    func testInfiniteModeStaysOnUntilTurnedOff() {
        let assertion = FakeSleepAssertion()
        let model = AwakeModel(assertion: assertion, automaticallyTicks: false)

        model.setInfinite(at: start)
        XCTAssertTrue(model.isInfinite)
        XCTAssertTrue(model.manualActive)
        XCTAssertTrue(assertion.isActive)
        XCTAssertEqual(model.progress, 1)
        XCTAssertEqual(model.statusText, "∞")
        XCTAssertEqual(model.source, .manual)

        model.advance(to: start.addingTimeInterval(10_000))
        XCTAssertTrue(model.isOn)

        model.turnOffManual(at: start.addingTimeInterval(10_001))
        XCTAssertFalse(model.isOn)
        XCTAssertFalse(assertion.isActive)
    }

    func testInfiniteModeKeepsThePreviousManualDuration() {
        let assertion = FakeSleepAssertion()
        let model = AwakeModel(assertion: assertion, automaticallyTicks: false)

        model.setDuration(60, at: start)
        model.setInfinite(at: start.addingTimeInterval(1))
        model.turnOffManual(at: start.addingTimeInterval(2))
        model.toggle()

        XCTAssertEqual(model.durationMinutes, 60)
        XCTAssertEqual(model.remaining, 3_600)
        XCTAssertTrue(model.manualActive)
    }

    func testFocusAndManualReasonsShareOneAssertion() {
        let assertion = FakeSleepAssertion()
        let model = AwakeModel(assertion: assertion, automaticallyTicks: false)

        model.setFocusActive(true)
        XCTAssertTrue(assertion.isActive)
        XCTAssertEqual(model.source, .focus)
        XCTAssertEqual(model.statusText, "Focus session")
        XCTAssertEqual(model.progress, 1)

        model.setDuration(15, at: start)
        XCTAssertTrue(assertion.isActive)
        XCTAssertEqual(model.source, .manual)

        model.turnOffManual(at: start.addingTimeInterval(1))
        XCTAssertTrue(assertion.isActive)
        XCTAssertEqual(model.source, .focus)

        model.setFocusActive(false)
        XCTAssertFalse(assertion.isActive)
        XCTAssertFalse(model.isOn)
        XCTAssertEqual(model.statusText, "off")
    }

    func testAdvanceWithoutManualDoesNothing() {
        let assertion = FakeSleepAssertion()
        let model = AwakeModel(assertion: assertion, automaticallyTicks: false)

        model.setFocusActive(true)
        model.advance(to: start.addingTimeInterval(10_000))

        XCTAssertEqual(model.remaining, 0)
        XCTAssertTrue(model.isOn)
        XCTAssertTrue(assertion.isActive)
    }

    func testManualStatusUsesTheDeadline() {
        let model = AwakeModel(automaticallyTicks: false)
        model.setDuration(15, at: start)
        XCTAssertTrue(model.statusText.hasPrefix("until "))
    }

    func testScheduledUntilKeepsThePreviousPresetDuration() {
        let assertion = FakeSleepAssertion()
        let model = AwakeModel(assertion: assertion, automaticallyTicks: false)
        let now = Date()
        let target = Calendar.current.date(
            byAdding: .hour,
            value: 2,
            to: now
        )!

        model.setUntil(target, at: now)

        XCTAssertTrue(model.isOn)
        XCTAssertTrue(model.isScheduled)
        XCTAssertTrue(assertion.isActive)
        XCTAssertEqual(model.durationMinutes, 30)
        XCTAssertEqual(model.remaining, 7_200, accuracy: 2)
        XCTAssertEqual(model.progress, 1, accuracy: 0.001)

        model.advance(to: now.addingTimeInterval(3_600))
        XCTAssertEqual(model.progress, 0.5, accuracy: 0.001)
    }

    func testPastUntilTimeMeansTomorrow() {
        let assertion = FakeSleepAssertion()
        let model = AwakeModel(assertion: assertion, automaticallyTicks: false)
        let now = Date()
        let past = now.addingTimeInterval(-60)

        model.setUntil(past, at: now)

        XCTAssertTrue(model.isScheduled)
        XCTAssertTrue(model.manualActive)
        XCTAssertGreaterThan(model.manualDeadline ?? now, now)
        let interval = model.manualDeadline?.timeIntervalSince(now) ?? 0
        XCTAssertGreaterThan(interval, 23 * 3_600)
        XCTAssertLessThanOrEqual(interval, 24 * 3_600)
        XCTAssertTrue(
            model.statusText.hasPrefix("until "),
            "unexpected status: \(model.statusText)"
        )
    }

    func testScheduledStatusMentionsTomorrowWhenNeeded() {
        let model = AwakeModel(automaticallyTicks: false)
        let now = Date()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!

        model.setUntil(tomorrow, at: now)

        XCTAssertTrue(
            model.statusText.hasPrefix("until tomorrow "),
            "unexpected status: \(model.statusText)"
        )
    }

    func testTurningOffAScheduleReleasesTheAssertion() {
        let assertion = FakeSleepAssertion()
        let model = AwakeModel(assertion: assertion, automaticallyTicks: false)

        model.setUntil(Date().addingTimeInterval(3_600), at: Date())
        XCTAssertTrue(assertion.isActive)

        model.turnOffManual()
        XCTAssertFalse(model.isOn)
        XCTAssertFalse(model.isScheduled)
        XCTAssertFalse(assertion.isActive)
    }
}
