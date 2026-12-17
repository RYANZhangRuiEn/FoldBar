import AppKit
import Carbon.HIToolbox

/// Register one explicit hot key. No event taps or keyboard observers.
@MainActor
final class HotKey {
    private var handler: EventHandlerRef?
    private var item: EventHotKeyRef?
    var action: (() -> Void)?

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var hot = EventHotKeyID()
            let code = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                         EventParamType(typeEventHotKeyID), nil,
                                         MemoryLayout<EventHotKeyID>.size, nil, &hot)
            guard code == noErr, hot.signature == 0x464C4442, hot.id == 1 else {
                return OSStatus(eventNotHandledErr)
            }
            MainActor.assumeIsolated {
                Unmanaged<HotKey>.fromOpaque(context).takeUnretainedValue().action?()
            }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func bind(_ shortcut: Shortcut) -> Bool {
        if let item { UnregisterEventHotKey(item) }
        item = nil
        if shortcut == .off { return true }
        guard handler != nil else { return false }
        let key: Int
        var modifiers = controlKey | optionKey
        switch shortcut {
        case .off: return true
        case .controlOptionB: key = kVK_ANSI_B
        case .controlOptionM: key = kVK_ANSI_M
        case .controlOptionSpace: key = kVK_Space
        case .controlOptionCommandB:
            key = kVK_ANSI_B
            modifiers |= cmdKey
        }
        return RegisterEventHotKey(UInt32(key), UInt32(modifiers),
                                   EventHotKeyID(signature: 0x464C4442, id: 1),
                                   GetApplicationEventTarget(), 0, &item) == noErr
    }

    func stop() {
        if let item { UnregisterEventHotKey(item) }
        if let handler { RemoveEventHandler(handler) }
        item = nil
        handler = nil
    }
}
