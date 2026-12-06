import Carbon.HIToolbox
import Foundation

@MainActor
final class HotKeyManager {
    struct Binding {
        let id: UInt32
        let keyCode: UInt32
        let modifiers: UInt32
        let action: @MainActor () -> Void
    }

    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var eventHandlerRef: EventHandlerRef?
    private var actions: [UInt32: @MainActor () -> Void] = [:]

    private static let signature: OSType = 0x4245_4E54 // 'BENT'

    init(bindings: [Binding]) {
        register(bindings)
    }

    static func standardBindings(
        toggleFocus: @escaping @MainActor () -> Void,
        pickColor: @escaping @MainActor () -> Void
    ) -> [Binding] {
        [
            Binding(
                id: 1,
                keyCode: UInt32(kVK_Space),
                modifiers: UInt32(controlKey | optionKey),
                action: toggleFocus
            ),
            Binding(
                id: 2,
                keyCode: UInt32(kVK_ANSI_C),
                modifiers: UInt32(controlKey | optionKey),
                action: pickColor
            )
        ]
    }

    func isRegistered(id: UInt32) -> Bool {
        hotKeyRefs[id] != nil
    }

    fileprivate func perform(id: UInt32) {
        actions[id]?()
    }

    private func register(_ bindings: [Binding]) {
        actions = Dictionary(uniqueKeysWithValues: bindings.map { ($0.id, $0.action) })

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

        for binding in bindings {
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: binding.id)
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
                hotKeyRefs[binding.id] = ref
            } else {
                print("Bento: could not register hotkey id \(binding.id) (status \(status))")
            }
        }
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
