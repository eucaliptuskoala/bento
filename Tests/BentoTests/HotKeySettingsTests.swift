import XCTest
@testable import BentoCore

@MainActor
final class HotKeySettingsTests: XCTestCase {
    private func makeDefaults() -> (UserDefaults, String) {
        let name = "BentoTests.HotKeys.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return (defaults, name)
    }

    private let focusDefault = HotKeyShortcut(
        keyCode: 49,
        modifiers: [.control, .option]
    )
    private let colorDefault = HotKeyShortcut(
        keyCode: 8,
        modifiers: [.control, .option]
    )

    func testDefaultShortcuts() {
        XCTAssertEqual(HotKeyAction.defaultShortcuts[.focus], focusDefault)
        XCTAssertEqual(HotKeyAction.defaultShortcuts[.color], colorDefault)
        XCTAssertNil(HotKeyAction.defaultShortcuts[.openBento])
        XCTAssertEqual(HotKeyAction.allCases, [.focus, .color, .openBento])
    }

    func testStoreStartsWithDefaultShortcuts() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)

        XCTAssertEqual(store.hotKey(for: .focus), focusDefault)
        XCTAssertEqual(store.hotKey(for: .color), colorDefault)
        XCTAssertNil(store.hotKey(for: .openBento))
    }

    func testModifiersMatchCarbonMasks() {
        XCTAssertEqual(HotKeyModifiers.command.rawValue, 1 << 8)
        XCTAssertEqual(HotKeyModifiers.shift.rawValue, 1 << 9)
        XCTAssertEqual(HotKeyModifiers.option.rawValue, 1 << 11)
        XCTAssertEqual(HotKeyModifiers.control.rawValue, 1 << 12)
        XCTAssertTrue(HotKeyModifiers([.command]).hasGlobalModifier)
        XCTAssertTrue(HotKeyModifiers([.option]).hasGlobalModifier)
        XCTAssertTrue(HotKeyModifiers([.control]).hasGlobalModifier)
        XCTAssertFalse(HotKeyModifiers([.shift]).hasGlobalModifier)
        XCTAssertFalse(HotKeyModifiers().hasGlobalModifier)
    }

    func testValidatorRequiresAGlobalModifier() {
        let shortcut = HotKeyShortcut(keyCode: 49, modifiers: [.shift])
        XCTAssertEqual(
            HotKeyValidator.validate(shortcut, for: .openBento, against: [:]),
            .modifiersRequired
        )
    }

    func testValidatorDetectsConflicts() {
        let bindings = [HotKeyAction.focus: focusDefault]
        XCTAssertEqual(
            HotKeyValidator.validate(focusDefault, for: .color, against: bindings),
            .conflict(.focus)
        )
    }

    func testValidatorAllowsReusingTheSameShortcutForItself() {
        let bindings = [HotKeyAction.focus: focusDefault]
        XCTAssertNil(
            HotKeyValidator.validate(focusDefault, for: .focus, against: bindings)
        )
    }

    func testSetHotKeyPersistsKeyCodeAndModifiers() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onHotKeysChange = { changes += 1 }

        let shortcut = HotKeyShortcut(
            keyCode: 11,
            modifiers: [.command, .shift]
        )
        XCTAssertNil(store.setHotKey(shortcut, for: .openBento))
        XCTAssertEqual(changes, 1)
        XCTAssertEqual(store.hotKey(for: .openBento), shortcut)

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.hotKey(for: .openBento), shortcut)
        XCTAssertEqual(reloaded.hotKey(for: .focus), focusDefault)
        XCTAssertEqual(reloaded.hotKey(for: .color), colorDefault)

        let raw = defaults.dictionary(forKey: "Bento.hotKeys")
        let openRaw = raw?["openBento"] as? [String: Any]
        XCTAssertEqual((openRaw?["keyCode"] as? NSNumber)?.uint32Value, 11)
        XCTAssertEqual(
            (openRaw?["modifiers"] as? NSNumber)?.uint32Value,
            HotKeyModifiers([.command, .shift]).rawValue
        )
    }

    func testConflictingShortcutIsRejectedAndDoesNotOverwrite() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onHotKeysChange = { changes += 1 }

        let error = store.setHotKey(focusDefault, for: .color)

        XCTAssertEqual(error, .conflict(.focus))
        XCTAssertEqual(store.hotKey(for: .color), colorDefault)
        XCTAssertEqual(changes, 0)
        XCTAssertEqual(SettingsStore(defaults: defaults).hotKey(for: .color), colorDefault)
    }

    func testShortcutWithoutGlobalModifierIsRejected() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        let error = store.setHotKey(
            HotKeyShortcut(keyCode: 12, modifiers: [.shift]),
            for: .openBento
        )

        XCTAssertEqual(error, .modifiersRequired)
        XCTAssertNil(store.hotKey(for: .openBento))
    }

    func testClearingShortcutsPersistsEvenWhenAllAreCleared() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.setHotKey(nil, for: .focus)
        store.setHotKey(nil, for: .color)

        XCTAssertNil(store.hotKey(for: .focus))
        XCTAssertNil(store.hotKey(for: .color))

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertNil(reloaded.hotKey(for: .focus))
        XCTAssertNil(reloaded.hotKey(for: .color))
        XCTAssertNil(reloaded.hotKey(for: .openBento))
    }

    func testResetHotKeysRestoresDefaultsAndClearsFailures() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.setHotKey(
            HotKeyShortcut(keyCode: 2, modifiers: [.command, .option]),
            for: .openBento
        )
        store.setHotKey(nil, for: .focus)
        store.setHotKeyRegistrationFailures([.color])

        store.resetHotKeys()

        XCTAssertEqual(store.hotKey(for: .focus), focusDefault)
        XCTAssertEqual(store.hotKey(for: .color), colorDefault)
        XCTAssertNil(store.hotKey(for: .openBento))
        XCTAssertTrue(store.hotKeyRegistrationFailures.isEmpty)
        XCTAssertEqual(SettingsStore(defaults: defaults).hotKey(for: .focus), focusDefault)
    }

    func testRegistrationFailureIsClearedWhenThatShortcutChanges() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        store.setHotKeyRegistrationFailures([.focus, .color])

        store.setHotKey(
            HotKeyShortcut(keyCode: 2, modifiers: [.command, .option]),
            for: .focus
        )

        XCTAssertEqual(store.hotKeyRegistrationFailures, [.color])
        store.setHotKeyRegistrationFailures([])
        XCTAssertTrue(store.hotKeyRegistrationFailures.isEmpty)
    }

    func testReplaceHotKeysSanitizesInvalidAndDuplicateBindings() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onHotKeysChange = { changes += 1 }

        store.replaceHotKeyBindings([
            .focus: HotKeyShortcut(keyCode: 49, modifiers: [.shift]),
            .color: colorDefault,
            .openBento: colorDefault
        ])

        XCTAssertNil(store.hotKey(for: .focus))
        XCTAssertEqual(store.hotKey(for: .color), colorDefault)
        XCTAssertNil(store.hotKey(for: .openBento))
        XCTAssertEqual(changes, 1)
    }

    func testStoredShortcutsWithoutGlobalModifierAreDropped() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set(true, forKey: "Bento.hotKeysConfigured")
        defaults.set(
            [
                "focus": [
                    "keyCode": 49,
                    "modifiers": Int(HotKeyModifiers.shift.rawValue)
                ],
                "color": [
                    "keyCode": 8,
                    "modifiers": 0
                ],
                "openBento": [
                    "keyCode": 7,
                    "modifiers": Int(HotKeyModifiers([.control, .option]).rawValue)
                ]
            ],
            forKey: "Bento.hotKeys"
        )

        let store = SettingsStore(defaults: defaults)

        XCTAssertNil(store.hotKey(for: .focus))
        XCTAssertNil(store.hotKey(for: .color))
        XCTAssertEqual(
            store.hotKey(for: .openBento),
            HotKeyShortcut(keyCode: 7, modifiers: [.control, .option])
        )
    }

    func testCorruptHotKeyDataFallsBackToEmptyWhenConfigured() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set(true, forKey: "Bento.hotKeysConfigured")
        defaults.set("not a dictionary", forKey: "Bento.hotKeys")

        let store = SettingsStore(defaults: defaults)

        XCTAssertTrue(store.hotKeyBindings.isEmpty)
    }

    func testUnknownModifierBitsAreMaskedOnLoad() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set(true, forKey: "Bento.hotKeysConfigured")
        let rawModifiers = HotKeyModifiers([.command, .option]).rawValue | (1 << 20)
        defaults.set(
            [
                "focus": [
                    "keyCode": 49,
                    "modifiers": Int(rawModifiers)
                ]
            ],
            forKey: "Bento.hotKeys"
        )

        let store = SettingsStore(defaults: defaults)

        XCTAssertEqual(
            store.hotKey(for: .focus),
            HotKeyShortcut(keyCode: 49, modifiers: [.command, .option])
        )
    }

    func testActionAvailabilityFollowsModules() {
        let all = Set(AppFeature.allCases)
        XCTAssertTrue(HotKeyAction.focus.isAvailable(in: all))
        XCTAssertTrue(HotKeyAction.color.isAvailable(in: all))
        XCTAssertTrue(HotKeyAction.openBento.isAvailable(in: all))

        let colorOnly: Set<AppFeature> = [.color]
        XCTAssertFalse(HotKeyAction.focus.isAvailable(in: colorOnly))
        XCTAssertTrue(HotKeyAction.color.isAvailable(in: colorOnly))
        XCTAssertTrue(HotKeyAction.openBento.isAvailable(in: colorOnly))
        XCTAssertEqual(HotKeyAction.focus.requiredFeature, .focus)
        XCTAssertEqual(HotKeyAction.color.requiredFeature, .color)
        XCTAssertNil(HotKeyAction.openBento.requiredFeature)
    }

    func testRecordingStateCallbackFiresOnTransitions() {
        let (defaults, name) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }

        let store = SettingsStore(defaults: defaults)
        var changes = 0
        store.onRecordingStateChange = { changes += 1 }

        store.isRecordingHotKey = true
        store.isRecordingHotKey = true
        store.isRecordingHotKey = false

        XCTAssertEqual(changes, 2)
    }
}
