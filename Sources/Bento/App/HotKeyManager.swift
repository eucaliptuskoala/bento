import BentoCore
import Carbon.HIToolbox
import Foundation

@MainActor
final class HotKeyManager {
    struct Binding {
        let action: HotKeyAction
        let keyCode: UInt32
        let modifiers: UInt32
        let handler: @MainActor () -> Void
    }

    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var handlers: [UInt32: @MainActor () -> Void] = [:]
    private var eventHandlerRef: EventHandlerRef?

    private static let signature: OSType = 0x4245_4E54 // 'BENT'

    init() {
        installEventHandler()
    }

    convenience init(bindings: [Binding]) {
        self.init()
        _ = update(bindings: bindings)
    }

    static func id(for action: HotKeyAction) -> UInt32 {
        switch action {
        case .focus: return 1
        case .color: return 2
        case .openBento: return 3
        }
    }

    /// Replaces all registered shortcuts and returns the actions macOS refused
    /// to register (usually because another app already owns the shortcut).
    @discardableResult
    func update(bindings: [Binding]) -> [HotKeyAction: OSStatus] {
        unregisterAll()
        var failures: [HotKeyAction: OSStatus] = [:]

        for binding in bindings {
            let id = Self.id(for: binding.action)
            guard handlers[id] == nil else { continue }

            let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(
                binding.keyCode,
                binding.modifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if status == noErr, let ref {
                hotKeyRefs[id] = ref
                handlers[id] = binding.handler
            } else {
                failures[binding.action] = status
                print("Bento: could not register hotkey \(binding.action.rawValue) (status \(status))")
            }
        }
        return failures
    }

    func isRegistered(_ action: HotKeyAction) -> Bool {
        hotKeyRefs[Self.id(for: action)] != nil
    }

    func isRegistered(id: UInt32) -> Bool {
        hotKeyRefs[id] != nil
    }

    fileprivate func perform(id: UInt32) {
        handlers[id]?()
    }

    private func installEventHandler() {
        guard eventHandlerRef == nil else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            bentoHotKeyHandler,
            1,
            &eventType,
            userData,
            &eventHandlerRef
        )
    }

    private func unregisterAll() {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        handlers.removeAll()
    }

    deinit {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }
}

private func bentoHotKeyHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let userData, let event else { return OSStatus(eventNotHandledErr) }

    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr else { return OSStatus(eventNotHandledErr) }

    let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
    MainActor.assumeIsolated {
        manager.perform(id: hotKeyID.id)
    }
    return noErr
}
