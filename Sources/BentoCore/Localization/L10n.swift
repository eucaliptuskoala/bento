import Foundation

/// Looks up user-facing text in the app bundle.
///
/// English text is the key. Inside `Bento.app` the lookup follows the user's
/// preferred language; outside a bundled app (unit tests, the preview renderer
/// run from `.build`, developer diagnostics) there is no localization, so the
/// key comes back unchanged and the app stays in English.
public enum L10n {
    private static var bundle: Bundle { .main }

    /// The language the bundle is running in, not the system region. Dates and
    /// plural forms follow the interface language, so a Russian interface on a
    /// US-region Mac still says «5 устройств» and «18:00».
    public static var locale: Locale {
        guard let identifier = bundle.preferredLocalizations.first,
              identifier != "Base"
        else {
            return .current
        }
        return Locale(identifier: identifier)
    }

    public static func t(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    public static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), locale: locale, arguments: arguments)
    }

    /// Resolves a plural format from `Localizable.stringsdict`. The explicit
    /// locale is required: `String.localizedStringWithFormat` otherwise picks
    /// plural rules from the region, which is wrong for a Russian interface on
    /// a Mac whose region is not Russia.
    public static func count(_ key: String, _ count: Int) -> String {
        let format = t(key)
        guard format != key else {
            return fallbackCount(key, count) ?? key
        }
        return String(format: format, locale: locale, count)
    }

    /// English used when the bundle carries no localization, so unit tests,
    /// `--self-test` and CLI output stay deterministic.
    private static func fallbackCount(_ key: String, _ count: Int) -> String? {
        switch key {
        case "usb.deviceCount":
            return "\(count) \(count == 1 ? "device" : "devices")"
        case "usb.hubCount":
            return "\(count) \(count == 1 ? "hub" : "hubs")"
        case "usb.hubWithPorts":
            return "Hub · \(count) \(count == 1 ? "port" : "ports")"
        case "notif.breakBody":
            return "Your \(count) minute break has started."
        case "notif.longBreakBody":
            return "Your \(count) minute long break has started."
        case "cyclesUnit":
            return count == 1 ? "cycle" : "cycles"
        default:
            return nil
        }
    }
}
