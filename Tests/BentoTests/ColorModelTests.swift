import XCTest
@testable import BentoCore

@MainActor
final class ColorModelTests: XCTestCase {
    private static let legacyKey = "Bento.recentColors"
    private static let libraryKey = "Bento.colorLibrary.v1"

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
        XCTAssertEqual(model.recents.map(\.color), [color("#C24A25")])
        XCTAssertEqual(ColorModel(defaults: defaults).recents, model.recents)
    }

    func testSelectMovesAnExistingColorToTheFront() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let model = ColorModel(defaults: defaults)
        model.select(color("#C24A25"))
        let original = model.recents[0]
        model.select(color("#4F6F4A"))
        model.select(color("#C24A25"))

        XCTAssertEqual(model.current, color("#C24A25"))
        XCTAssertEqual(model.recents.map(\.color), [color("#C24A25"), color("#4F6F4A")])
        XCTAssertEqual(model.recents.first, original)
    }

    func testHistoryIsCappedAtTwentyFourColors() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let model = ColorModel(defaults: defaults)
        for channel in 1...26 {
            model.select(BentoColor(red: 0, green: 0, blue: UInt8(channel)))
        }

        XCTAssertEqual(model.recents.count, 24)
        XCTAssertEqual(model.recents.first?.color.blue, 26)
        XCTAssertEqual(model.recents.last?.color.blue, 3)
        XCTAssertEqual(ColorModel(defaults: defaults).recents, model.recents)
    }

    func testMigratesSanitizedLegacyHistoryOnce() throws {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let legacy = ["#C24A25", "not-a-color", "#c24a25", "#4F6F4A", "#123", "#123456"]
        defaults.set(legacy, forKey: Self.legacyKey)

        let model = ColorModel(defaults: defaults)
        XCTAssertEqual(model.current, color("#C24A25"))
        XCTAssertEqual(
            model.recents.map(\.color),
            [color("#C24A25"), color("#4F6F4A"), color("#112233"), color("#123456")]
        )
        XCTAssertTrue(model.pinned.isEmpty)
        let data = try XCTUnwrap(defaults.data(forKey: Self.libraryKey))
        XCTAssertEqual(ColorModel(defaults: defaults).recents, model.recents)
        XCTAssertEqual(defaults.data(forKey: Self.libraryKey), data)
        XCTAssertEqual(defaults.stringArray(forKey: Self.legacyKey), legacy)
    }

    func testLoadTruncatesHistory() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let stored = (0..<30).map { String(format: "#0000%02X", $0) }
        defaults.set(stored, forKey: Self.legacyKey)

        let model = ColorModel(defaults: defaults)
        XCTAssertEqual(model.recents.count, ColorModel.maxRecents)
    }

    func testIgnoresWrongStoredType() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("nope", forKey: Self.legacyKey)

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
        XCTAssertEqual(second.recents, first.recents)
    }

    func testClearHistoryKeepsTheCurrentColorAndPinsAfterReload() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let model = ColorModel(defaults: defaults)
        model.pin(color("#4F6F4A"))
        model.select(color("#C24A25"))
        model.clearHistory()

        let reloaded = ColorModel(defaults: defaults)
        XCTAssertEqual(reloaded.current, color("#C24A25"))
        XCTAssertTrue(reloaded.recents.isEmpty)
        XCTAssertEqual(reloaded.pinned, model.pinned)
    }

    func testCorruptLibraryFallsBackToLegacyHistory() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(Data("{ broken".utf8), forKey: Self.libraryKey)
        defaults.set(["#123"], forKey: Self.legacyKey)

        let recovered = ColorModel(defaults: defaults)
        XCTAssertEqual(recovered.current, color("#112233"))
        XCTAssertEqual(ColorModel(defaults: defaults).recents, recovered.recents)
    }

    func testPinAndUnpinKeepIdentityWithoutDuplicatingColors() throws {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let model = ColorModel(defaults: defaults)
        let first = color("#C24A25")
        let second = color("#4F6F4A")
        model.select(first)
        let original = try XCTUnwrap(model.recents.first)
        XCTAssertTrue(model.pin(first))
        XCTAssertTrue(model.pin(second))
        model.rename(id: original.id, to: " Accent  red ")
        model.select(first)
        XCTAssertTrue(model.pin(first))
        XCTAssertEqual(model.pinned.map(\.color), [second, first])
        XCTAssertEqual(model.pinned.last?.name, "Accent red")
        XCTAssertTrue(model.recents.isEmpty)

        let reloaded = ColorModel(defaults: defaults)
        XCTAssertEqual(reloaded.pinned, model.pinned)
        reloaded.unpin(first)
        XCTAssertEqual(reloaded.recents, [original])
        XCTAssertFalse(reloaded.isPinned(first))
        XCTAssertEqual(reloaded.current, first)
    }

    func testPinLimitDoesNotEvictExistingPinsOrDropTheRecentColor() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let model = ColorModel(defaults: defaults)
        for channel in 1...16 {
            XCTAssertTrue(model.pin(BentoColor(red: UInt8(channel), green: 0, blue: 0)))
        }
        let next = color("#C24A25")
        model.select(next)
        XCTAssertFalse(model.pin(next))
        XCTAssertEqual(model.pinned.count, 16)
        XCTAssertEqual(model.recents.first?.color, next)
    }

    func testNameIsSingleLineBoundedAndBlankNamesUseHex() throws {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let model = ColorModel(defaults: defaults)
        let swatch = color("#C24A25")
        model.select(swatch)
        let id = try XCTUnwrap(model.recents.first?.id)
        model.rename(id: id, to: "Only for pins")
        XCTAssertNil(model.recents.first?.name)
        model.pin(swatch)
        model.rename(id: id, to: "  café\nmarine\0\tblue  ")
        XCTAssertEqual(model.pinned.first?.displayName, "café marine blue")
        model.rename(id: id, to: String(repeating: "🧑🏽‍🎨", count: 50))
        XCTAssertEqual(model.pinned.first?.name?.count, 40)
        model.rename(id: id, to: "   \n")
        XCTAssertNil(model.pinned.first?.name)
        XCTAssertEqual(model.pinned.first?.displayName, swatch.hex)
    }

    func testExportUsesPinnedThenRecentsThenCurrent() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let model = ColorModel(defaults: defaults)
        XCTAssertTrue(model.exportEntries.isEmpty)

        let first = color("#C24A25")
        let second = color("#4F6F4A")
        model.select(first)
        model.select(second)
        XCTAssertEqual(model.exportEntries.map(\.color), [second, first])
        model.pin(first)
        XCTAssertEqual(model.exportEntries.map(\.color), [first])
        model.unpin(first)
        model.clearHistory()
        XCTAssertEqual(model.exportEntries.map(\.color), [second])
    }
}
