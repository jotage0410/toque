// A system-wide keyboard shortcut through Carbon's RegisterEventHotKey: public, works with any app in front
// and needs no permission (unlike watching every key press).

import Carbon.HIToolbox

final class GlobalHotKey {
    private static var handlers: [UInt32: () -> Void] = [:]
    private static var eventHandler: EventHandlerRef?
    private static var nextID: UInt32 = 1
    private static let signature: OSType = 0x546F_7175 // "Toqu"

    private var reference: EventHotKeyRef?
    private let id: UInt32

    /// ⌃⌥⌘T: show or hide the bar on screen.
    static let screenBarKeyCode = UInt32(kVK_ANSI_T)
    static let screenBarModifiers = UInt32(controlKey | optionKey | cmdKey)

    /// Registers the shortcut, or returns nil when another app already owns it.
    init?(keyCode: UInt32, modifiers: UInt32, action: @escaping () -> Void) {
        Self.installHandler()
        id = Self.nextID
        Self.nextID += 1
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(keyCode, modifiers, EventHotKeyID(signature: Self.signature, id: id),
                                         GetApplicationEventTarget(), 0, &reference)
        guard status == noErr, let reference = reference else {
            NSLog("Toque: the shortcut could not be registered (\(status)); another app may use it")
            return nil
        }
        self.reference = reference
        Self.handlers[id] = action
    }

    deinit {
        if let reference = reference { UnregisterEventHotKey(reference) }
        Self.handlers[id] = nil
    }

    private static func installHandler() {
        guard eventHandler == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            var hotKey = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKey)
            guard status == noErr, hotKey.signature == GlobalHotKey.signature else { return OSStatus(eventNotHandledErr) }
            DispatchQueue.main.async { GlobalHotKey.handlers[hotKey.id]?() }
            return noErr
        }, 1, &type, nil, &eventHandler)
    }
}
