import AppKit
import Carbon.HIToolbox

/// System-wide keys that work while another app is in front, with separate press and release,
/// so a key can be held to talk. Carbon hot keys need no permission, and they swallow the key.
final class HotKeys {
    private struct Action {
        let down: () -> Void
        let up: (() -> Void)?
    }

    private var actions: [UInt32: Action] = [:]
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var nextID: UInt32 = 1
    private var handler: EventHandlerRef?

    init() {
        let specs = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        let me = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard status == noErr else { return status }
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            let keys = Unmanaged<HotKeys>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                guard let action = keys.actions[id.id] else { return }
                if pressed { action.down() } else { action.up?() }
            }
            return noErr
        }, 2, specs, me, &handler)
    }

    /// Registers a key with modifiers (Carbon masks such as controlKey | optionKey, or 0 for none).
    @discardableResult
    func register(keyCode: Int, modifiers: Int, down: @escaping () -> Void, up: (() -> Void)? = nil) -> UInt32? {
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x5643_5253), id: id) // "VCRS"
        let status = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hotKeyID, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else {
            NSLog("VoiceCursor: could not register key \(keyCode): \(status)")
            return nil
        }
        refs[id] = ref
        actions[id] = Action(down: down, up: up)
        return id
    }

    func unregister(_ id: UInt32) {
        if let ref = refs.removeValue(forKey: id) { UnregisterEventHotKey(ref) }
        actions.removeValue(forKey: id)
    }
}
