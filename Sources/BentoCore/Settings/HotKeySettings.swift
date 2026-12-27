import Foundation

/// Logical modifier keys for a global shortcut. Raw values intentionally match
/// Carbon's `cmdKey`, `shiftKey`, `optionKey` and `controlKey` masks.
public struct HotKeyModifiers: OptionSet, Hashable, Codable, Sendable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public static let command = HotKeyModifiers(rawValue: 1 << 8)
    public static let shift = HotKeyModifiers(rawValue: 1 << 9)
    public static let option = HotKeyModifiers(rawValue: 1 << 11)
    public static let control = HotKeyModifiers(rawValue: 1 << 12)

    public static let globalModifiers: HotKeyModifiers = [.command, .option, .control]
    public static let supported: HotKeyModifiers = [.command, .shift, .option, .control]

    /// At least one strong modifier is required; Shift alone would turn normal
    /// typing into global shortcuts.
    public var hasGlobalModifier: Bool {
        !intersection(Self.globalModifiers).isEmpty
    }
}

/// A global shortcut stored by physical key code, so it keeps working when the
/// user switches keyboard layouts.
public struct HotKeyShortcut: Hashable, Codable, Sendable {
    public var keyCode: UInt32
    public var modifiers: HotKeyModifiers

    public init(keyCode: UInt32, modifiers: HotKeyModifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}

public enum HotKeyAction: String, CaseIterable, Identifiable, Codable, Sendable {
    case focus
    case color
    case openBento

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .focus: return "Toggle focus"
        case .color: return "Pick color"
        case .openBento: return "Open Bento"
        }
    }

    /// The module that must be enabled for this shortcut to be active.
    /// `nil` means the action is always available.
    public var requiredFeature: AppFeature? {
        switch self {
        case .focus: return .focus
        case .color: return .color
        case .openBento: return nil
        }
    }

    public func isAvailable(in features: Set<AppFeature>) -> Bool {
        guard let requiredFeature else { return true }
        return features.contains(requiredFeature)
    }

    /// Carbon virtual key codes, matching `kVK_Space` and `kVK_ANSI_C`.
    public static let defaultShortcuts: [HotKeyAction: HotKeyShortcut] = [
        .focus: HotKeyShortcut(
            keyCode: 49,
            modifiers: [.control, .option]
        ),
        .color: HotKeyShortcut(
            keyCode: 8,
            modifiers: [.control, .option]
        )
    ]
}

public enum HotKeyValidationError: Equatable, Sendable {
    case modifiersRequired
    case conflict(HotKeyAction)
}

public enum HotKeyValidator {
    public static func validate(
        _ shortcut: HotKeyShortcut,
        for action: HotKeyAction,
        against bindings: [HotKeyAction: HotKeyShortcut]
    ) -> HotKeyValidationError? {
        guard shortcut.modifiers.hasGlobalModifier else {
            return .modifiersRequired
        }
        for other in HotKeyAction.allCases where other != action {
            if bindings[other] == shortcut {
                return .conflict(other)
            }
        }
        return nil
    }
}
