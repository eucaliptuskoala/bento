import XCTest
@testable import BentoCore

@MainActor
final class PomodoroEngineTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    func testSetDurationClampsAndResetsPhase() {
        let engine = PomodoroEngine(automaticallyTicks: false)

        engine.setDuration(minutes: 0)
        XCTAssertEqual(engine.focusMinutes, 1)
        XCTAssertEqual(engine.remaining, 60)
        XCTAssertEqual(engine.phase, .focus)

        engine.setDuration(minutes: 200)
        XCTAssertEqual(engine.focusMinutes, 120)
        XCTAssertEqual(engine.remaining, 7_200)

        engine.phase = .breakTime
        engine.remaining = 0
        engine.setDuration(minutes: 10)
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertEqual(engine.focusMinutes, 10)
        XCTAssertEqual(engine.remaining, 600)
    }

    func testSetDurationIsIgnoredWhileRunningOrPaused() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 25)
        engine.start(at: start)
        engine.setDuration(minutes: 5)
        XCTAssertEqual(engine.focusMinutes, 25)

        engine.pause(at: start.addingTimeInterval(60))
        engine.setDuration(minutes: 5)
        XCTAssertEqual(engine.focusMinutes, 25)
    }

    func testStartTickPauseAndResume() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 5)
        engine.start(at: start)

        XCTAssertTrue(engine.isRunning)
        XCTAssertFalse(engine.isPaused)

        engine.advance(to: start.addingTimeInterval(61))
        XCTAssertEqual(engine.remaining, 239, accuracy: 0.001)

        engine.pause(at: start.addingTimeInterval(61))
        XCTAssertFalse(engine.isRunning)
        XCTAssertTrue(engine.isPaused)
        XCTAssertEqual(engine.remaining, 239, accuracy: 0.001)

        engine.start(at: start.addingTimeInterval(121))
        engine.advance(to: start.addingTimeInterval(180))
        XCTAssertTrue(engine.isRunning)
        XCTAssertEqual(engine.remaining, 180, accuracy: 0.001)
    }

    func testFocusCompletionRollsIntoBreakAndBreakReturnsToFocus() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 1)
        engine.breakMinutes = 2

        var finished: [PomodoroEngine.Phase] = []
        engine.onPhaseFinished = { finished.append($0) }

        engine.start(at: start)
        engine.advance(to: start.addingTimeInterval(61))

        XCTAssertEqual(finished, [.focus])
        XCTAssertEqual(engine.phase, .breakTime)
        XCTAssertEqual(engine.cyclesCompleted, 1)
        XCTAssertTrue(engine.isRunning)
        XCTAssertEqual(engine.remaining, 120, accuracy: 0.001)

        engine.advance(to: start.addingTimeInterval(181))

        XCTAssertEqual(finished, [.focus, .breakTime])
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertFalse(engine.isRunning)
        XCTAssertEqual(engine.remaining, 60, accuracy: 0.001)
    }

    func testSkipPhaseAlternatesWithoutNotification() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 25)

        var phases: [PomodoroEngine.Phase] = []
        engine.onPhaseFinished = { phases.append($0) }

        engine.skipPhase(at: start)
        XCTAssertEqual(engine.phase, .breakTime)
        XCTAssertEqual(engine.cyclesCompleted, 1)
        XCTAssertTrue(engine.isRunning)
        XCTAssertEqual(engine.remaining, 300)

        engine.skipPhase(at: start.addingTimeInterval(1))
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertFalse(engine.isRunning)
        XCTAssertEqual(engine.remaining, 1_500)
        XCTAssertTrue(phases.isEmpty)
    }

    func testRestartPhaseStartsTheCurrentPhaseAgain() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 5)
        engine.start(at: start)
        engine.advance(to: start.addingTimeInterval(60))

        engine.restartPhase(at: start.addingTimeInterval(100))
        XCTAssertTrue(engine.isRunning)
        XCTAssertEqual(engine.remaining, 300, accuracy: 0.001)

        engine.advance(to: start.addingTimeInterval(130))
        XCTAssertEqual(engine.remaining, 270, accuracy: 0.001)
    }

    func testResetRestoresFocusDuration() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 5)
        engine.start(at: start)
        engine.advance(to: start.addingTimeInterval(60))

        engine.reset()
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertFalse(engine.isRunning)
        XCTAssertFalse(engine.isPaused)
        XCTAssertEqual(engine.remaining, 300)
        XCTAssertEqual(engine.timeText, "05:00")
    }

    func testElapsedFractionIsClamped() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 5)

        XCTAssertEqual(engine.elapsedFraction, 0)

        engine.remaining = 150
        XCTAssertEqual(engine.elapsedFraction, 0.5, accuracy: 0.001)

        engine.remaining = -10
        XCTAssertEqual(engine.elapsedFraction, 1, accuracy: 0.001)
    }

    func testStartWithZeroRemainingRestartsThePhase() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 5)
        engine.remaining = 0

        engine.start(at: start)
        XCTAssertTrue(engine.isRunning)
        XCTAssertEqual(engine.remaining, 300)
    }

    func testFormatBoundaries() {
        XCTAssertEqual(PomodoroEngine.format(0), "00:00")
        XCTAssertEqual(PomodoroEngine.format(59), "00:59")
        XCTAssertEqual(PomodoroEngine.format(60), "01:00")
        XCTAssertEqual(PomodoroEngine.format(3_599), "59:59")
        XCTAssertEqual(PomodoroEngine.format(3_600), "1:00:00")
        XCTAssertEqual(PomodoroEngine.format(7_200), "2:00:00")
        XCTAssertEqual(PomodoroEngine.format(-10), "00:00")
    }

    func testConfigureClampsBreakSettings() {
        let engine = PomodoroEngine(automaticallyTicks: false)

        engine.configure(
            breakMinutes: 0,
            longBreakMinutes: 0,
            longBreakEvery: 0,
            autoStartFocus: true
        )
        XCTAssertEqual(engine.breakMinutes, 1)
        XCTAssertEqual(engine.longBreakMinutes, 1)
        XCTAssertEqual(engine.longBreakEvery, 2)
        XCTAssertTrue(engine.autoStartFocus)

        engine.configure(
            breakMinutes: 120,
            longBreakMinutes: 5,
            longBreakEvery: 99,
            autoStartFocus: false
        )
        XCTAssertEqual(engine.breakMinutes, 60)
        XCTAssertEqual(engine.longBreakMinutes, 60)
        XCTAssertEqual(engine.longBreakEvery, 8)
        XCTAssertFalse(engine.autoStartFocus)
    }

    func testLongBreakStartsAfterTheConfiguredNumberOfCycles() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.configure(
            breakMinutes: 5,
            longBreakMinutes: 15,
            longBreakEvery: 2,
            autoStartFocus: false
        )
        engine.setDuration(minutes: 1)

        engine.start(at: start)
        engine.advance(to: start.addingTimeInterval(61))

        XCTAssertEqual(engine.phase, .breakTime)
        XCTAssertEqual(engine.cyclesCompleted, 1)
        XCTAssertFalse(engine.currentBreakIsLong)
        XCTAssertEqual(engine.phaseTitle, "BREAK")
        XCTAssertEqual(engine.remaining, 300, accuracy: 0.001)

        // Let the short break finish, then complete a second focus.
        engine.advance(to: start.addingTimeInterval(361))
        engine.start(at: start.addingTimeInterval(400))
        engine.advance(to: start.addingTimeInterval(461))

        XCTAssertEqual(engine.phase, .breakTime)
        XCTAssertEqual(engine.cyclesCompleted, 2)
        XCTAssertTrue(engine.currentBreakIsLong)
        XCTAssertEqual(engine.phaseTitle, "LONG BREAK")
        XCTAssertEqual(engine.remaining, 900, accuracy: 0.001)
        XCTAssertEqual(engine.activeBreakMinutes, 15)
    }

    func testAutoStartFocusAfterABreak() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.configure(
            breakMinutes: 1,
            longBreakMinutes: 2,
            longBreakEvery: 4,
            autoStartFocus: true
        )
        engine.setDuration(minutes: 1)

        engine.start(at: start)
        engine.advance(to: start.addingTimeInterval(61))
        XCTAssertEqual(engine.phase, .breakTime)

        engine.advance(to: start.addingTimeInterval(121))
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertTrue(engine.isRunning)
        XCTAssertEqual(engine.remaining, 60, accuracy: 0.001)
    }

    func testBreakDoesNotAutoStartFocusByDefault() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.breakMinutes = 1
        engine.setDuration(minutes: 1)

        engine.start(at: start)
        engine.advance(to: start.addingTimeInterval(61))
        engine.advance(to: start.addingTimeInterval(121))

        XCTAssertEqual(engine.phase, .focus)
        XCTAssertFalse(engine.isRunning)
    }

    func testExtendAddsTimeWhileRunningAndPaused() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 5)
        engine.start(at: start)
        engine.advance(to: start.addingTimeInterval(60))

        XCTAssertEqual(engine.totalSeconds, 300, accuracy: 0.001)
        engine.extend(by: 5)
        XCTAssertEqual(engine.remaining, 540, accuracy: 0.001)
        XCTAssertEqual(engine.totalSeconds, 600, accuracy: 0.001)

        engine.advance(to: start.addingTimeInterval(100))
        XCTAssertEqual(engine.remaining, 500, accuracy: 0.001)

        engine.pause(at: start.addingTimeInterval(100))
        engine.extend(by: 5)
        XCTAssertEqual(engine.remaining, 800, accuracy: 0.001)
        XCTAssertEqual(engine.totalSeconds, 900, accuracy: 0.001)
        XCTAssertTrue(engine.isPaused)
    }

    func testExtendIsIgnoredBeforeThePhaseStarts() {
        let engine = PomodoroEngine(automaticallyTicks: false)
        engine.setDuration(minutes: 5)

        engine.extend(by: 5)
        XCTAssertEqual(engine.remaining, 300, accuracy: 0.001)
        XCTAssertEqual(engine.totalSeconds, 300, accuracy: 0.001)
    }
}
