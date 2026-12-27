import XCTest
@testable import BentoCore

final class LanguagePreferenceTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "BentoTests.Language.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testFreshDefaultsFollowTheSystem() {
        XCTAssertEqual(LanguagePreference.current(in: defaults), .system)
    }

    func testApplyingRussianWritesTheBundleOverride() {
        LanguagePreference.apply(.russian, in: defaults)

        XCTAssertEqual(LanguagePreference.current(in: defaults), .russian)
        XCTAssertEqual(
            defaults.string(forKey: LanguagePreference.defaultsKey),
            "ru"
        )
        XCTAssertEqual(
            defaults.stringArray(forKey: LanguagePreference.appleLanguagesKey),
            ["ru"]
        )
    }

    func testApplyingEnglishWritesTheBundleOverride() {
        LanguagePreference.apply(.english, in: defaults)

        XCTAssertEqual(LanguagePreference.current(in: defaults), .english)
        XCTAssertEqual(
            defaults.stringArray(forKey: LanguagePreference.appleLanguagesKey),
            ["en"]
        )
    }

    func testApplyingSystemRemovesTheOverride() {
        LanguagePreference.apply(.russian, in: defaults)
        LanguagePreference.apply(.system, in: defaults)

        XCTAssertEqual(LanguagePreference.current(in: defaults), .system)
        let stored = defaults.persistentDomain(forName: suiteName)
        XCTAssertNil(stored?[LanguagePreference.defaultsKey])
        XCTAssertNil(stored?[LanguagePreference.appleLanguagesKey])
    }

    func testUnknownStoredLanguageFallsBackToSystem() {
        defaults.set("de", forKey: LanguagePreference.defaultsKey)

        XCTAssertEqual(LanguagePreference.current(in: defaults), .system)
    }

    func testResetRemovesTheOverride() {
        LanguagePreference.apply(.russian, in: defaults)

        LanguagePreference.reset(in: defaults)

        XCTAssertEqual(LanguagePreference.current(in: defaults), .system)
        let stored = defaults.persistentDomain(forName: suiteName)
        XCTAssertNil(stored?[LanguagePreference.defaultsKey])
        XCTAssertNil(stored?[LanguagePreference.appleLanguagesKey])
    }
}
