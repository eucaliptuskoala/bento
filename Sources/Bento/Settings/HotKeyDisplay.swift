import BentoCore
import Carbon.HIToolbox
import Foundation

/// Formats a stored key code and modifiers for display. The stored binding is
/// layout-independent; only the label follows the current keyboard layout.
enum HotKeyDisplay {
    static func string(for shortcut: HotKeyShortcut) -> String {
        modifiersString(shortcut.modifiers) + keyName(for: shortcut.keyCode)
    }

    static func modifiersString(_ modifiers: HotKeyModifiers) -> String {
        var result = ""
        if modifiers.contains(.control) { result += "⌃" }
        if modifiers.contains(.option) { result += "⌥" }
        if modifiers.contains(.shift) { result += "⇧" }
        if modifiers.contains(.command) { result += "⌘" }
        return result
    }

    static func keyName(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_Space: return L10n.t("Space")
        case kVK_Return: return L10n.t("Return")
        case kVK_Tab: return L10n.t("Tab")
        case kVK_Escape: return L10n.t("Escape")
        case kVK_Delete: return L10n.t("Delete")
        case kVK_ForwardDelete: return L10n.t("Forward Delete")
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_Home: return L10n.t("Home")
        case kVK_End: return L10n.t("End")
        case kVK_PageUp: return L10n.t("Page Up")
        case kVK_PageDown: return L10n.t("Page Down")
        default: break
        }

        if let functionKey = functionKeys[Int(keyCode)] {
            return functionKey
        }
        if let character = layoutCharacter(for: keyCode) {
            return character
        }
        return L10n.format("Key %lld", Int(keyCode))
    }

    private static let functionKeys: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4",
        kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
        kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16",
        kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20"
    ]

    private static func layoutCharacter(for keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?
            .takeRetainedValue()
            ?? TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            let pointer = TISGetInputSourceProperty(
                source,
                kTISPropertyUnicodeKeyLayoutData
            )
        else {
            return nil
        }

        let layoutData = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        return layoutData.withUnsafeBytes { raw -> String? in
            guard let layout = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
                return nil
            }
            var deadKeyState: UInt32 = 0
            var length: Int = 0
            var characters = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(
                layout,
                UInt16(keyCode),
                UInt16(kUCKeyActionDisplay),
                0,
                UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState,
                characters.count,
                &length,
                &characters
            )
            guard status == noErr, length > 0 else { return nil }
            return String(utf16CodeUnits: characters, count: length).uppercased()
        }
    }
}
