import XCTest
@testable import BentoCore

@MainActor
final class ColorModelTests: XCTestCase {
    private static let key = "Bento.recentColors"

    private func makeDefaults() -> (UserDefaults, String) {
        let name = "BentoTests.Color.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return (defaults, name)
    }

    private func color(_ hex: String) -> BentoColor {
        BentoColor(hex: hex)!
    }

    func testStartsEmpty() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let model = ColorModel(defaults: defaults)
        XCTAssertNil(model.current)
        XCTAssertEqual(model.recents, [])
    }

    func testSelectUpdatesCurrentAndHistory() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let model = ColorModel(defaults: defaults)
        model.select(color("#C24A25"))

        XCTAssertEqual(model.current, color("#C24A25"))
        XCTAssertEqual(model.recents, [color("#C24A25")])
        XCTAssertEqual(defaults.stringArray(forKey: Self.key), ["#C24A25"])
    }

    func testSelectMovesAnExistingColorToTheFront() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let model = ColorModel(defaults: defaults)
        model.select(color("#C24A25"))
        model.select(color("#4F6F4A"))
        model.select(color("#C24A25"))

        XCTAssertEqual(model.current, color("#C24A25"))
        XCTAssertEqual(model.recents, [color("#C24A25"), color("#4F6F4A")])
    }

    func testHistoryIsCappedAtEightColors() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let model = ColorModel(defaults: defaults)
        let hexes = ["#000001", "#000002", "#000003", "#000004", "#000005",
                     "#000006", "#000007", "#000008", "#000009", "#00000A"]
        for hex in hexes {
            model.select(color(hex))
        }

        XCTAssertEqual(model.recents.count, ColorModel.maxRecents)
        XCTAssertEqual(model.recents.first, color("#00000A"))
        XCTAssertEqual(model.recents.last, color("#000003"))
        XCTAssertEqual(defaults.stringArray(forKey: Self.key)?.count, 8)
    }

    func testLoadsSanitizedHistory() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set(
            ["#C24A25", "not-a-color", "#c24a25", "#4F6F4A", "#123", "#123456"],
            forKey: Self.key
        )

        let model = ColorModel(defaults: defaults)
        XCTAssertEqual(model.current, color("#C24A25"))
        XCTAssertEqual(
            model.recents,
            [color("#C24A25"), color("#4F6F4A"), color("#112233"), color("#123456")]
        )
    }

    func testLoadTruncatesHistory() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let stored = (0..<12).map { String(format: "#0000%02X", $0) }
        defaults.set(stored, forKey: Self.key)

        let model = ColorModel(defaults: defaults)
        XCTAssertEqual(model.recents.count, ColorModel.maxRecents)
    }

    func testIgnoresWrongStoredType() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("nope", forKey: Self.key)

        let model = ColorModel(defaults: defaults)
        XCTAssertTrue(model.recents.isEmpty)
        XCTAssertNil(model.current)
    }

    func testPersistsAcrossInstances() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let first = ColorModel(defaults: defaults)
        first.select(color("#C24A25"))
        first.select(color("#4F6F4A"))

        let second = ColorModel(defaults: defaults)
        XCTAssertEqual(second.current, color("#4F6F4A"))
        XCTAssertEqual(second.recents, [color("#4F6F4A"), color("#C24A25")])
    }

    func testClearHistoryKeepsTheCurrentColor() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let model = ColorModel(defaults: defaults)
        model.select(color("#C24A25"))
        model.clearHistory()

        XCTAssertEqual(model.current, color("#C24A25"))
        XCTAssertTrue(model.recents.isEmpty)
        XCTAssertEqual(defaults.stringArray(forKey: Self.key), [])
    }
}
