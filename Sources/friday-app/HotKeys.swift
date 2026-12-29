import AppKit
import Carbon.HIToolbox
import FridayCore
import FridayUI

/// Shortcuts that work in every app.
///
/// For keys such as ⌃Space, the Mac tells Friday about those keys only. For a key like Right ⌘ alone, Friday
/// is told when ⌃⌥⇧⌘ change and that some other key was pressed, but it never looks at which one, apart from Esc.
@MainActor
final class HotKeys {
    private var keys: [UInt32: (ref: EventHotKeyRef?, down: () -> Void, up: () -> Void)] = [:]
    /// Keys like Right ⌘ alone.
    private var held: [UInt32: (shortcut: Shortcut, isDown: Bool)] = [:]
    private var handler: EventHandlerRef?
    private var watches: [Any] = []
    /// Some other key was pressed. True: it was Esc.
    var otherKey: (Bool) -> Void = { _ in }
    /// Someone wants to know about Esc for a while.
    var watchesEsc = false { didSet { if watchesEsc != oldValue { watch() } } }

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

    /// False: the Mac didn't accept it.
    @discardableResult
    func set(_ number: UInt32, _ shortcut: Shortcut, down: @escaping () -> Void, up: @escaping () -> Void = {}) -> Bool {
        remove(number)
        if shortcut.isHeldAlone {
            keys[number] = (nil, down, up)
            held[number] = (shortcut, false)
            watch()
            return true
        }
        var ref: EventHotKeyRef?
        RegisterEventHotKey(UInt32(shortcut.key), Self.flags(shortcut), EventHotKeyID(signature: 0x4652_4944, id: number), GetApplicationEventTarget(), 0, &ref)
        guard let ref else { return false }
        keys[number] = (ref, down, up)
        return true
    }

    func remove(_ number: UInt32) {
        if let old = keys.removeValue(forKey: number), let ref = old.ref { UnregisterEventHotKey(ref) }
        held[number] = nil
        watch()
    }
    func removeAll() { for number in keys.keys { remove(number) } }

    private static func flags(_ shortcut: Shortcut) -> UInt32 {
        let flags = ["⌃": controlKey, "⌥": optionKey, "⇧": shiftKey, "⌘": cmdKey]
        return UInt32(shortcut.modifiers.reduce(0) { $0 | (flags[$1] ?? 0) })
    }

    // MARK: A key alone

    private func watch() {
        let needed = watchesEsc || !held.isEmpty
        guard needed == watches.isEmpty else { return }
        for old in watches { NSEvent.removeMonitor(old) }
        watches = []
        guard needed else { return }
        let kinds: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        // One for the other apps, and one for Friday's own windows.
        if let all = NSEvent.addGlobalMonitorForEvents(matching: kinds, handler: { [weak self] event in MainActor.assumeIsolated { self?.happened(event) } }) { watches.append(all) }
        if let own = NSEvent.addLocalMonitorForEvents(matching: kinds, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.happened(event) }
            return event
        }) { watches.append(own) }
    }

    private func happened(_ event: NSEvent) {
        if event.type == .keyDown { return otherKey(event.keyCode == 53) }
        let now = HeldModifiers(event.modifierFlags)
        for (number, one) in held {
            let isExact = now.matches(one.shortcut), isMore = one.isDown && !isExact && now.includes(one.shortcut)
            if isMore { otherKey(false); continue }
            guard isExact != one.isDown else { continue }
            held[number]?.isDown = isExact
            isExact ? keys[number]?.down() : keys[number]?.up()
        }
    }

    // MARK: Who else has it

    /// The Mac doesn't say which app has a shortcut, but it does list its own. For two apps, their usual keys are known.
    static func other(using shortcut: Shortcut) -> String? {
        for (bundle, name, usual) in [
            ("com.raycast.macos", "Raycast", Shortcut(key: 49, name: "Space", modifiers: ["⌥"])),
            ("com.kitlangton.Hex", "Hex", Shortcut(modifiers: ["⌥"], side: .right)),
        ] where shortcut.overlaps(usual) && NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) != nil {
            return "\(name) often uses this key too"
        }
        guard !shortcut.isHeldAlone else { return nil }
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr, let all = list?.takeRetainedValue() as? [[String: Any]] else { return nil }
        let isTaken = all.contains {
            $0[kHISymbolicHotKeyEnabled] as? Bool == true && $0[kHISymbolicHotKeyCode] as? Int == shortcut.key && ($0[kHISymbolicHotKeyModifiers] as? Int).map { UInt32($0) & 0x1B00 } == flags(shortcut)
        }
        return isTaken ? "The Mac uses these keys itself" : nil
    }
}
