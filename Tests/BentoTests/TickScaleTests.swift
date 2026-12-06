import XCTest
@testable import BentoCore

final class TickScaleTests: XCTestCase {
    func testFractionMapsToWholeMinutes() {
        XCTAssertEqual(TickScale.minutes(forFraction: 0), 1)
        XCTAssertEqual(TickScale.minutes(forFraction: 0.25), 31)
        XCTAssertEqual(TickScale.minutes(forFraction: 0.5), 61)
        XCTAssertEqual(TickScale.minutes(forFraction: 0.75), 90)
        XCTAssertEqual(TickScale.minutes(forFraction: 1), 120)
    }

    func testFractionIsClamped() {
        XCTAssertEqual(TickScale.minutes(forFraction: -10), 1)
        XCTAssertEqual(TickScale.minutes(forFraction: 10), 120)
    }
}
