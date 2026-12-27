import AppKit
import BentoCore
import Combine

/// Captures the next key combination for a global shortcut. The recorder
/// consumes events while active so typing does not reach the settings pane and
/// the current global binding does not fire while it is being replaced.
@MainActor
final class HotKeyRecorderController: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var activeAction: HotKeyAction?
    @Published private(set) var message: String?
    @Published private(set) var messageAction: HotKeyAction?

    private weak var settings: SettingsStore?
    private var monitor: Any?
    private static weak var active: HotKeyRecorderController?

    func isRecording(_ action: HotKeyAction) -> Bool {
        isRecording && activeAction == action
    }

    func message(for action: HotKeyAction) -> String? {
        messageAction == action ? message : nil
    }

    deinit {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    func toggle(action: HotKeyAction, settings: SettingsStore) {
        if isRecording {
            cancel()
        } else {
            start(action: action, settings: settings)
        }
    }

    func start(action: HotKeyAction, settings: SettingsStore) {
        if Self.active !== self {
            Self.active?.cancel()
        }
        Self.active = self
        stopMonitoring()
        self.settings = settings
        activeAction = action
        message = nil
        messageAction = nil
        isRecording = true
        settings.isRecordingHotKey = true

        monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            let type = event.type
            let keyCode = UInt32(event.keyCode)
            let flags = event.modifierFlags
            let consumed = MainActor.assumeIsolated {
                self?.handle(type: type, keyCode: keyCode, flags: flags) ?? false
            }
            return consumed ? nil : event
        }
    }

    func cancel() {
        stopMonitoring()
        isRecording = false
        activeAction = nil
        if let settings {
            settings.isRecordingHotKey = false
        }
        settings = nil
        if Self.active === self {
            Self.active = nil
        }
    }

    func clearMessage() {
        if message != nil {
            message = nil
        }
        if messageAction != nil {
            messageAction = nil
        }
    }

    func clearShortcut(for action: HotKeyAction, settings: SettingsStore) {
        cancel()
        clearMessage()
        settings.setHotKey(nil, for: action)
    }

    private func stopMonitoring() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    private func handle(
        type: NSEvent.EventType,
        keyCode: UInt32,
        flags: NSEvent.ModifierFlags
    ) -> Bool {
        guard isRecording, let action = activeAction, let settings else {
            cancel()
            return false
        }

        // Any click outside the recording field cancels capture. The click is
        // swallowed so it does not accidentally start recording again.
        guard type == .keyDown else {
            cancel()
            return true
        }

        let filtered = flags.intersection([.command, .option, .control, .shift])
        var modifiers = HotKeyModifiers()
        if filtered.contains(.command) { modifiers.insert(.command) }
        if filtered.contains(.option) { modifiers.insert(.option) }
        if filtered.contains(.control) { modifiers.insert(.control) }
        if filtered.contains(.shift) { modifiers.insert(.shift) }

        if keyCode == 53, modifiers.isEmpty {
            cancel()
            return true
        }

        if (keyCode == 51 || keyCode == 117), !modifiers.hasGlobalModifier {
            clearShortcut(for: action, settings: settings)
            return true
        }

        let shortcut = HotKeyShortcut(keyCode: keyCode, modifiers: modifiers)
        if let error = HotKeyValidator.validate(
            shortcut,
            for: action,
            against: settings.hotKeyBindings
        ) {
            messageAction = action
            message = Self.message(for: error)
            cancel()
            return true
        }

        if let error = settings.setHotKey(shortcut, for: action) {
            messageAction = action
            message = Self.message(for: error)
        }
        cancel()
        return true
    }

    static func message(for error: HotKeyValidationError) -> String {
        switch error {
        case .modifiersRequired:
            return L10n.t("Include ⌘, ⌥ or ⌃ in the shortcut.")
        case .conflict(let other):
            return L10n.format("Already used by %@.", L10n.t(other.title))
        }
    }
}
