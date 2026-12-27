import Foundation

/// Interface language choices shown in Settings.
///
/// `system` keeps whatever macOS and the per-app language settings choose.
/// `english` and `russian` write an `AppleLanguages` override into the app's
/// preferences, so the next launch resolves the bundle in that language.
public enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case russian = "ru"

    public var id: String { rawValue }

    /// The name shown in the picker. Language names stay in their own language,
    /// the way macOS language pickers show them.
    public var title: String {
        switch self {
        case .system: return L10n.t("System")
        case .english: return "English"
        case .russian: return "Русский"
        }
    }
}

/// Reads and writes the interface language override.
///
/// `UserDefaults` is injectable so tests never touch the real app domain.
public enum LanguagePreference {
    public static let defaultsKey = "Bento.language"
    public static let appleLanguagesKey = "AppleLanguages"

    public static func current(in defaults: UserDefaults = .standard) -> AppLanguage {
        guard let raw = defaults.string(forKey: defaultsKey) else {
            return .system
        }
        return AppLanguage(rawValue: raw) ?? .system
    }

    public static func apply(_ language: AppLanguage, in defaults: UserDefaults = .standard) {
        switch language {
        case .system:
            defaults.removeObject(forKey: defaultsKey)
            defaults.removeObject(forKey: appleLanguagesKey)
        case .english, .russian:
            defaults.set(language.rawValue, forKey: defaultsKey)
            defaults.set([language.rawValue], forKey: appleLanguagesKey)
        }
        defaults.synchronize()
    }

    /// Removes the interface-language override so the next launch follows macOS.
    public static func reset(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: defaultsKey)
        defaults.removeObject(forKey: appleLanguagesKey)
        defaults.synchronize()
    }
}
