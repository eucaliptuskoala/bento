import XCTest
@testable import BentoCore

final class BentoColorTests: XCTestCase {
    func testHexParsingAcceptsCommonForms() {
        let full = BentoColor(hex: "#C24A25")
        XCTAssertEqual(full?.red, 194)
        XCTAssertEqual(full?.green, 74)
        XCTAssertEqual(full?.blue, 37)

        XCTAssertEqual(BentoColor(hex: "c24a25"), full)
        XCTAssertEqual(BentoColor(hex: "  #4f6f4a \n"), BentoColor(red: 79, green: 111, blue: 74))
        XCTAssertEqual(BentoColor(hex: "#FFF"), BentoColor(red: 255, green: 255, blue: 255))
        XCTAssertEqual(BentoColor(hex: "123"), BentoColor(red: 17, green: 34, blue: 51))
    }

    func testHexParsingRejectsInvalidInput() {
        XCTAssertNil(BentoColor(hex: ""))
        XCTAssertNil(BentoColor(hex: "#"))
        XCTAssertNil(BentoColor(hex: "#12"))
        XCTAssertNil(BentoColor(hex: "#1234"))
        XCTAssertNil(BentoColor(hex: "#1234567"))
        XCTAssertNil(BentoColor(hex: "#GGGGGG"))
        XCTAssertNil(BentoColor(hex: "persimmon"))
    }

    func testFormatting() {
        let color = BentoColor(red: 194, green: 74, blue: 37)
        XCTAssertEqual(color.hex, "#C24A25")
        XCTAssertEqual(color.rgbText, "rgb(194, 74, 37)")
        XCTAssertEqual(color.hslText, "hsl(14, 68%, 45%)")
    }

    func testDoubleComponentsAreClampedAndRounded() {
        XCTAssertEqual(
            BentoColor(srgbRed: 1.2, green: -0.2, blue: 0.5),
            BentoColor(red: 255, green: 0, blue: 128)
        )
        XCTAssertEqual(BentoColor(srgbRed: 0.5, green: 0.5, blue: 0.5).hex, "#808080")
    }

    func testPrimaryHues() {
        XCTAssertEqual(BentoColor(red: 255, green: 0, blue: 0).hslText, "hsl(0, 100%, 50%)")
        XCTAssertEqual(BentoColor(red: 0, green: 255, blue: 0).hslText, "hsl(120, 100%, 50%)")
        XCTAssertEqual(BentoColor(red: 0, green: 0, blue: 255).hslText, "hsl(240, 100%, 50%)")
        XCTAssertEqual(BentoColor(red: 255, green: 255, blue: 0).hslText, "hsl(60, 100%, 50%)")
        XCTAssertEqual(BentoColor(red: 0, green: 255, blue: 255).hslText, "hsl(180, 100%, 50%)")
        XCTAssertEqual(BentoColor(red: 255, green: 0, blue: 255).hslText, "hsl(300, 100%, 50%)")
    }

    func testGreysHaveNoSaturation() {
        XCTAssertEqual(BentoColor(red: 0, green: 0, blue: 0).hslText, "hsl(0, 0%, 0%)")
        XCTAssertEqual(BentoColor(red: 255, green: 255, blue: 255).hslText, "hsl(0, 0%, 100%)")
        XCTAssertEqual(BentoColor(red: 128, green: 128, blue: 128).hsl.saturation, 0, accuracy: 0.0001)
    }

    func testHueWrapsIntoRange() {
        // A red with a tiny amount of blue is just below 360 degrees.
        let color = BentoColor(red: 255, green: 0, blue: 1)
        XCTAssertGreaterThanOrEqual(color.hsl.hue, 0)
        XCTAssertLessThan(color.hsl.hue, 360)
        XCTAssertEqual(color.hslText, "hsl(0, 100%, 50%)")
    }

    func testForegroundContrast() {
        XCTAssertFalse(BentoColor(red: 0, green: 0, blue: 0).prefersDarkForeground)
        XCTAssertTrue(BentoColor(red: 255, green: 255, blue: 255).prefersDarkForeground)
        XCTAssertTrue(BentoColor(hex: "#FFE08A")!.prefersDarkForeground)
        XCTAssertFalse(BentoColor(hex: "#1D1B18")!.prefersDarkForeground)
        XCTAssertFalse(BentoColor(hex: "#C24A25")!.prefersDarkForeground)
    }

    func testValueSemantics() {
        let color = BentoColor(hex: "#4F6F4A")!
        XCTAssertEqual(color, BentoColor(hex: "4f6f4a"))
        XCTAssertEqual(Set([color, BentoColor(hex: "4f6f4a")!]).count, 1)
    }
}
