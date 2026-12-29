import Carbon.HIToolbox
import FridayUI

/// Shortcuts that work in every app. The Mac tells Friday about these keys only, and nothing else you type.
@MainActor
final class HotKeys {
    private var keys: [UInt32: (ref: EventHotKeyRef, down: () -> Void, up: () -> Void)] = [:]
    private var handler: EventHandlerRef?

    init() {
        var kinds = [kEventHotKeyPressed, kEventHotKeyReleased].map { EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0)) }
        InstallEventHandler(GetApplicationEventTarget(), { _, event, me in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let isDown = GetEventKind(event) == UInt32(kEventHotKeyPressed), number = id.id
            nonisolated(unsafe) let me = me
            MainActor.assumeIsolated {
                guard let me, let key = Unmanaged<HotKeys>.fromOpaque(me).takeUnretainedValue().keys[number] else { return }
                isDown ? key.down() : key.up()
            }
            return noErr
        }, kinds.count, &kinds, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    /// False: another app has this shortcut already.
    @discardableResult
    func set(_ number: UInt32, _ shortcut: Shortcut, down: @escaping () -> Void, up: @escaping () -> Void = {}) -> Bool {
        remove(number)
        let flags = ["⌃": controlKey, "⌥": optionKey, "⇧": shiftKey, "⌘": cmdKey]
        var ref: EventHotKeyRef?
        RegisterEventHotKey(UInt32(shortcut.key), UInt32(shortcut.modifiers.reduce(0) { $0 | (flags[$1] ?? 0) }), EventHotKeyID(signature: 0x4652_4944, id: number), GetApplicationEventTarget(), 0, &ref)
        guard let ref else { return false }
        keys[number] = (ref, down, up)
        return true
    }

    func remove(_ number: UInt32) { if let old = keys.removeValue(forKey: number) { UnregisterEventHotKey(old.ref) } }
    func removeAll() { for number in keys.keys { remove(number) } }
}
