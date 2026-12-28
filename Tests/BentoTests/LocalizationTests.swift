import XCTest

/// Guards the English/Russian catalogs and catches UI literals that were never
/// added to them.
final class LocalizationTests: XCTestCase {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    private static let languages = ["en", "ru"]

    private func strings(_ language: String) throws -> [String: String] {
        let url = Self.root
            .appendingPathComponent("Resources/\(language).lproj/Localizable.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(
            from: data,
            options: [],
            format: nil
        )
        guard let values = plist as? [String: String] else {
            throw CatalogError.invalidStrings(url.path)
        }
        return values
    }

    private func plurals(_ language: String) throws -> [String: [String: Any]] {
        let url = Self.root
            .appendingPathComponent("Resources/\(language).lproj/Localizable.stringsdict")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(
            from: data,
            options: [],
            format: nil
        )
        guard let values = plist as? [String: [String: Any]] else {
            throw CatalogError.invalidStrings(url.path)
        }
        return values
    }

    private enum CatalogError: Error, CustomStringConvertible {
        case invalidStrings(String)

        var description: String {
            switch self {
            case .invalidStrings(let path): return "invalid strings catalog: \(path)"
            }
        }
    }

    func testCatalogsHaveTheSameKeys() throws {
        let en = try strings("en")
        let ru = try strings("ru")
        XCTAssertEqual(
            Set(en.keys).symmetricDifference(ru.keys).sorted(),
            [],
            "English and Russian catalogs must use the same keys"
        )
    }

    func testValuesAreNotEmpty() throws {
        for language in Self.languages {
            for (key, value) in try strings(language) {
                XCTAssertFalse(
                    value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    "\(language): \(key) has an empty translation"
                )
            }
        }
    }

    func testModuleSetupHotKeyAndAboutKeysExist() throws {
        let en = try strings("en")
        let ru = try strings("ru")
        // Keys passed through `L10n.t(variable)` or built dynamically are not
        // caught by the source scanner, so list them explicitly.
        let keys = [
            "Focus", "Awake", "Devices", "Color",
            "Pomodoro timer, breaks and presets.",
            "Keep the Mac awake for a chosen time.",
            "USB devices, hubs and safe eject.",
            "Screen picker, palettes and contrast.",
            "Toggle focus", "Pick color", "Open Bento",
            "featureToggleLabel", "featureOffNote",
            "MODULES", "HOTKEYS", "SETUP", "RESET", "NOTIFICATIONS",
            "CURRENT SHORTCUTS", "Welcome to Bento", "Bento Setup",
            "Done", "Not set", "Reset Bento?", "Reset Bento…",
            "About Bento", "Privacy", "Open Setup…",
            "Version %@ (%@)", "Key %lld",
            "Clear shortcut for %@", "Record shortcut for %@",
            "Already used by %@.",
            "Appearance", "Focus & Breaks", "Modules", "Shortcuts",
            "System", "About & Reset", "MIT License"
        ]
        for key in keys {
            XCTAssertNotNil(en[key], "en: missing \(key)")
            XCTAssertNotNil(ru[key], "ru: missing \(key)")
        }
    }

    func testFormatSpecifiersMatch() throws {
        let en = try strings("en")
        let ru = try strings("ru")
        for key in Set(en.keys).intersection(ru.keys) {
            XCTAssertEqual(
                Self.specifiers(in: en[key] ?? ""),
                Self.specifiers(in: ru[key] ?? ""),
                "\(key): format specifiers differ between languages"
            )
        }
    }

    func testPluralRules() throws {
        let en = try plurals("en")
        let ru = try plurals("ru")
        XCTAssertEqual(Set(en.keys), Set(ru.keys))

        for language in Self.languages {
            let expected: Set<String> = language == "en"
                ? ["one", "other"]
                : ["one", "few", "many", "other"]

            for (key, value) in try plurals(language) {
                let variable = Self.variable(for: value)
                XCTAssertNotEqual(variable, "invalid", "\(key): missing plural variable")
                XCTAssertEqual(
                    Set(value.keys),
                    ["NSStringLocalizedFormatKey", variable],
                    "\(key): unexpected plural structure"
                )
                guard let rules = value[variable] as? [String: Any] else {
                    XCTFail("\(key): plural rule dictionary is missing")
                    continue
                }
                XCTAssertEqual(
                    rules["NSStringFormatSpecTypeKey"] as? String,
                    "NSStringPluralRuleType",
                    "\(key): wrong plural rule type"
                )
                XCTAssertEqual(
                    rules["NSStringFormatValueTypeKey"] as? String,
                    "lld",
                    "\(key): plural value type must be lld"
                )
                XCTAssertEqual(
                    Set(rules.keys).subtracting([
                        "NSStringFormatSpecTypeKey", "NSStringFormatValueTypeKey"
                    ]),
                    expected,
                    "\(key): \(language) plural categories are incomplete"
                )
                for category in expected {
                    let format = rules[category] as? String ?? ""
                    XCTAssertFalse(
                        format.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        "\(key): \(category) plural is empty"
                    )
                }
            }
        }
    }

    func testEveryUILiteralIsLocalized() throws {
        let en = try strings("en")
        let ru = try strings("ru")
        let enPlurals = Set(try plurals("en").keys)
        let ruPlurals = Set(try plurals("ru").keys)

        var missing: [String] = []
        for (file, source) in try sources() {
            for (key, pattern) in try Self.literals(in: source) {
                if key.isEmpty || Self.allowed.contains(key) { continue }
                if pattern == "L10n.count" {
                    if !enPlurals.contains(key) { missing.append("\(file): \(key) missing in en.stringsdict") }
                    if !ruPlurals.contains(key) { missing.append("\(file): \(key) missing in ru.stringsdict") }
                } else {
                    if en[key] == nil { missing.append("\(file): \"\(key)\" missing in en.strings") }
                    if ru[key] == nil { missing.append("\(file): \"\(key)\" missing in ru.strings") }
                }
            }
        }
        XCTAssertEqual(missing, [], missing.joined(separator: "\n"))
    }

    // MARK: - Scanning

    private static let allowed: Set<String> = [
        "BENTO", "Bento", "macOS", "Aa", "HEX", "#RRGGBB", "AA", "AAA",
        "WCAG 2.2", "∞", "⌃⌥C", "Development"
    ]

    private static let patterns: [(name: String, regex: NSRegularExpression)] = {
        let raw: [(String, String)] = [
            ("Text", #"Text\("([^"\\]+)"\)"#),
            ("SectionHeader", #"SectionHeader\("([^"\\]+)""#),
            ("ActionText", #"ActionText\(title: "([^"\\]+)""#),
            ("Chip", #"Chip\(\s*title: "([^"\\]+)""#),
            ("Button", #"Button\("([^"\\]+)"\)"#),
            ("Menu", #"Menu\("([^"\\]+)"\)"#),
            ("Label", #"Label\("([^"\\]+)""#),
            ("help", #"\.help\("([^"\\]+)"\)"#),
            ("accessibilityLabel", #"\.accessibilityLabel\("([^"\\]+)"\)"#),
            ("withTitle", #"withTitle: "([^"\\]+)""#),
            ("title", #"\.title = "([^"\\]+)""#),
            ("colorSlot", #"colorSlot\("([^"\\]+)""#),
            ("L10n.t", #"L10n\.t\("([^"\\]+)"\)"#),
            ("L10n.format", #"L10n\.format\("([^"\\]+)""#),
            ("L10n.count", #"L10n\.count\("([^"\\]+)""#)
        ]
        return raw.compactMap { name, pattern in
            guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
            return (name, regex)
        }
    }()

    private static func literals(in source: String) throws -> [(String, String)] {
        var result: [(String, String)] = []
        for (name, regex) in patterns {
            let range = NSRange(source.startIndex..., in: source)
            for match in regex.matches(in: source, range: range) {
                guard match.numberOfRanges > 1,
                      let captured = Range(match.range(at: 1), in: source) else { continue }
                result.append((String(source[captured]), name))
            }
        }
        return result
    }

    private func sources() throws -> [(String, String)] {
        let directories = ["Sources/Bento", "Sources/BentoCore"]
        var result: [(String, String)] = []
        for directory in directories {
            let root = Self.root.appendingPathComponent(directory)
            let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: nil
            )
            while let url = enumerator?.nextObject() as? URL {
                guard url.pathExtension == "swift" else { continue }
                let source = try String(contentsOf: url, encoding: .utf8)
                result.append((url.path.replacingOccurrences(of: Self.root.path + "/", with: ""), source))
            }
        }
        return result
    }

    // MARK: - Helpers

    private static func specifiers(in format: String) -> [String] {
        let regex = try! NSRegularExpression(
            pattern: #"%(?:\d+\$)?(?:@|lld|ld|d|\.\d+f)"#
        )
        let range = NSRange(format.startIndex..., in: format)
        return regex.matches(in: format, range: range).compactMap { match in
            guard let value = Range(match.range, in: format) else { return nil }
            return String(format[value])
        }.sorted()
    }

    private static func variable(for plural: [String: Any]) -> String {
        guard let format = plural["NSStringLocalizedFormatKey"] as? String,
              let start = format.range(of: "%#@"),
              let end = format.range(of: "@", range: start.upperBound..<format.endIndex)
        else {
            return "invalid"
        }
        return String(format[start.upperBound..<end.lowerBound])
    }
}
