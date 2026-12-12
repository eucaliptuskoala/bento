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

    func testCopyFormatsAreReadyToPaste() {
        let color = BentoColor(red: 194, green: 74, blue: 37)
        XCTAssertEqual(ColorCopyFormat.hex.text(for: color), "#C24A25")
        XCTAssertEqual(ColorCopyFormat.rgb.text(for: color), "rgb(194, 74, 37)")
        XCTAssertEqual(ColorCopyFormat.hsl.text(for: color), "hsl(14, 68%, 45%)")
        XCTAssertEqual(
            ColorCopyFormat.swiftUI.text(for: color),
            "Color(.sRGB, red: 0.7608, green: 0.2902, blue: 0.1451, opacity: 1)"
        )
        XCTAssertEqual(
            ColorCopyFormat.nsColor.text(for: color),
            "NSColor(srgbRed: 0.7608, green: 0.2902, blue: 0.1451, alpha: 1)"
        )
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

    func testHSLRoundTripsAndWrapsHueInBothDirections() {
        for hex in ["#000000", "#767676", "#FFFFFF", "#C24A25", "#00FF00", "#FF0001", "#3E6F8E"] {
            let color = BentoColor(hex: hex)!
            let hsl = color.hsl
            for offset in [-720.0, 0, 360] {
                XCTAssertEqual(
                    BentoColor(hue: hsl.hue + offset, saturation: hsl.saturation, lightness: hsl.lightness),
                    color
                )
            }
        }
        XCTAssertEqual(BentoColor(hue: -.infinity, saturation: 1, lightness: 0.5).hex, "#FF0000")
        XCTAssertEqual(BentoColor(hue: 180, saturation: .nan, lightness: 0.5).hex, "#808080")
    }

    func testHarmonyRotationsUseTheBaseColorAndPreserveGrey() {
        let red = BentoColor(hex: "#FF0000")!
        XCTAssertEqual(ColorHarmony.complementary.swatches(from: red).map(\.hex), ["#FF0000", "#00FFFF"])
        XCTAssertEqual(ColorHarmony.analogous.swatches(from: red).map(\.hex), ["#FF0000", "#FF0080", "#FF8000"])
        XCTAssertEqual(ColorHarmony.triadic.swatches(from: red).map(\.hex), ["#FF0000", "#00FF00", "#0000FF"])
        let gray = BentoColor(hex: "#808080")!
        XCTAssertEqual(ColorHarmony.triadic.swatches(from: gray), [gray, gray, gray])
    }

    func testForegroundContrast() {
        XCTAssertFalse(BentoColor(red: 0, green: 0, blue: 0).prefersDarkForeground)
        XCTAssertTrue(BentoColor(red: 255, green: 255, blue: 255).prefersDarkForeground)
        XCTAssertTrue(BentoColor(hex: "#FFE08A")!.prefersDarkForeground)
        XCTAssertFalse(BentoColor(hex: "#1D1B18")!.prefersDarkForeground)
        XCTAssertFalse(BentoColor(hex: "#C24A25")!.prefersDarkForeground)
    }

    func testWCAGContrastIsSymmetricAndMeetsPublishedReferenceValues() {
        XCTAssertEqual(BentoColor.black.relativeLuminance, 0, accuracy: 0.000001)
        XCTAssertEqual(BentoColor.white.relativeLuminance, 1, accuracy: 0.000001)
        XCTAssertEqual(BentoColor.black.contrastRatio(with: .white), 21, accuracy: 0.000001)
        XCTAssertEqual(BentoColor.white.contrastRatio(with: .white), 1, accuracy: 0.000001)
        let gray = BentoColor(hex: "#767676")!
        let almost = BentoColor(hex: "#777777")!
        XCTAssertGreaterThan(gray.contrastRatio(with: .white), 4.5)
        XCTAssertLessThan(almost.contrastRatio(with: .white), 4.5)
        XCTAssertEqual(gray.contrastRatio(with: .white), BentoColor.white.contrastRatio(with: gray))
    }

    func testWCAGThresholdsUseTheUnroundedRatio() {
        let thresholds: [(ContrastRequirement, Double)] = [
            (.aaNormal, 4.5), (.aaLarge, 3), (.aaaNormal, 7), (.aaaLarge, 4.5)
        ]
        for (requirement, ratio) in thresholds {
            XCTAssertEqual(requirement.minimumRatio, ratio)
            XCTAssertTrue(requirement.isMet(by: ratio))
            XCTAssertFalse(requirement.isMet(by: ratio.nextDown))
        }
    }

    func testValueSemantics() {
        let color = BentoColor(hex: "#4F6F4A")!
        XCTAssertEqual(color, BentoColor(hex: "4f6f4a"))
        XCTAssertEqual(Set([color, BentoColor(hex: "4f6f4a")!]).count, 1)
    }
}
