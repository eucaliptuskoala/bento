import XCTest
@testable import BentoCore

final class ThemePresetTests: XCTestCase {
    func testPresetCatalog() {
        XCTAssertEqual(
            ThemePreset.allCases,
            [.paper, .ember, .catppuccin, .everforest, .solarized, .tokyoNight, .nord]
        )
        XCTAssertEqual(ThemePreset.paper.title, "Paper")
        XCTAssertEqual(ThemePreset.ember.title, "Ember")
        XCTAssertEqual(ThemePreset.tokyoNight.title, "Tokyo Night")
        XCTAssertEqual(ThemePreset(rawValue: "tokyo-night"), .tokyoNight)
        XCTAssertEqual(Set(ThemePreset.allCases.map(\.rawValue)).count, 7)
    }

    func testPaperMatchesTheOriginalBentoIdentity() {
        let light = ThemePreset.paper.light
        XCTAssertEqual(light.paper.hexString, "#F7F5EF")
        XCTAssertEqual(light.card.hexString, "#FFFFFF")
        XCTAssertEqual(light.ink.hexString, "#1D1B18")
        XCTAssertEqual(light.secondary.hexString, "#7C766B")
        XCTAssertEqual(light.hairline.hexString, "#E4DFD4")
        XCTAssertEqual(light.selection.hexString, "#EFEAE0")
        XCTAssertEqual(light.accent.hexString, "#C24A25")
        XCTAssertEqual(light.success.hexString, "#4F6F4A")

        let dark = ThemePreset.paper.dark
        XCTAssertEqual(dark.paper.hexString, "#171614")
        XCTAssertEqual(dark.card.hexString, "#1E1D1B")
        XCTAssertEqual(dark.ink.hexString, "#F3F0E9")
        XCTAssertEqual(dark.secondary.hexString, "#9A9388")
        XCTAssertEqual(dark.hairline.hexString, "#2B2925")
        XCTAssertEqual(dark.selection.hexString, "#242220")
        XCTAssertEqual(dark.accent.hexString, "#FF7A4D")
        XCTAssertEqual(dark.success.hexString, "#93B78C")
    }

    func testEveryPresetMeetsTheContrastFloorInLightAndDark() {
        for preset in ThemePreset.allCases {
            for scheme in ThemeScheme.allCases {
                let palette = preset.palette(for: scheme)
                let context = "\(preset.rawValue) \(scheme.rawValue)"

                for surface in [ThemeToken.paper, .card, .selection] {
                    let ratio = palette.ink.contrastRatio(with: palette[surface])
                    XCTAssertGreaterThanOrEqual(
                        ratio,
                        7.0,
                        "\(context): ink on \(surface.rawValue) is \(ratio)"
                    )
                }

                for foreground in [ThemeToken.secondary, .accent, .success] {
                    for surface in [ThemeToken.paper, .card] {
                        let ratio = palette[foreground].contrastRatio(with: palette[surface])
                        XCTAssertGreaterThanOrEqual(
                            ratio,
                            4.0,
                            "\(context): \(foreground.rawValue) on \(surface.rawValue) is \(ratio)"
                        )
                    }
                }
            }
        }
    }

    func testPaperAtLeastMatchesThePublishedFloors() {
        for scheme in ThemeScheme.allCases {
            let paper = ThemePreset.paper.palette(for: scheme)
            for surface in [ThemeToken.paper, .card, .selection] {
                XCTAssertGreaterThanOrEqual(paper.ink.contrastRatio(with: paper[surface]), 7.0)
            }
            for foreground in [ThemeToken.secondary, .accent, .success] {
                for surface in [ThemeToken.paper, .card] {
                    XCTAssertGreaterThanOrEqual(
                        paper[foreground].contrastRatio(with: paper[surface]),
                        4.0
                    )
                }
            }
        }
    }

    func testEveryBorrowedPresetHasAttribution() {
        XCTAssertTrue(ThemePreset.paper.isOriginal)
        XCTAssertTrue(ThemePreset.ember.isOriginal)
        XCTAssertNil(ThemePreset.paper.credit)
        XCTAssertNil(ThemePreset.ember.credit)

        for preset in ThemePreset.allCases where !preset.isOriginal {
            let credit = preset.credit
            XCTAssertNotNil(credit, "\(preset.rawValue) is missing attribution")
            XCTAssertEqual(credit?.license, "MIT License")
            XCTAssertEqual(credit?.url.scheme, "https")
            XCTAssertFalse(credit?.author.isEmpty ?? true)
        }
    }

    func testThemeColorContrastAndHex() {
        let black = ThemeColor(hex: 0x000000)
        let white = ThemeColor(hex: 0xFFFFFF)
        XCTAssertEqual(black.contrastRatio(with: white), 21, accuracy: 0.01)
        XCTAssertEqual(white.contrastRatio(with: black), 21, accuracy: 0.01)
        XCTAssertEqual(ThemeColor(red: 0xC2, green: 0x4A, blue: 0x25).hexString, "#C24A25")
    }
}
