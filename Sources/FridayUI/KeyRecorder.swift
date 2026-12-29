import AppKit
import SwiftUI

/// Press it, then press the keys you want: with ⌃⌥⇧⌘, one of those alone, or F1 to F20.
struct KeyRecorder: View {
    @Environment(\.theme) private var theme
    @Binding var shortcut: Shortcut
    var isBig = false
    /// Told to pause Friday's own shortcuts while you choose.
    let recording: (Bool) -> Void
    @State private var watch: Any?
    @State private var hint: String?
    /// What you hold down right now.
    @State private var held: [String] = []
    /// The most that was down at once, and on which side.
    @State private var most = HeldModifiers()
    @State private var over = false

    private var isRecording: Bool { watch != nil }
    private static let order = ["⌃", "⌥", "⇧", "⌘"]

    var body: some View {
        Button { isRecording ? end() : start() } label: { if isBig { big } else { small } }
            .buttonStyle(.plain)
            .onHover { over = $0 }
            .onDisappear(perform: end)
            // Another app took the keys, and the keyboard with them.
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in end() }
            .accessibilityLabel("Shortcut").accessibilityValue(shortcut.text).accessibilityHint("Press it, then press the keys you want")
    }

    private var big: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                let caps = isRecording ? held : shortcut.caps
                if caps.isEmpty { KeyCap(text: "…", isLit: true) } else { ForEach(caps, id: \.self) { KeyCap(text: $0, isLit: isRecording || over) } }
            }
            Text(isRecording ? hint ?? "Press the keys you want. Esc keeps the old ones." : "\(shortcut.text). Click to change it.").font(.note).foregroundStyle(isRecording ? theme.glow : theme.quiet)
        }
        .padding(.horizontal, 26).padding(.vertical, 6).contentShape(.rect)
    }

    private var small: some View {
        Text(isRecording ? hint ?? (held.isEmpty ? "Press keys" : held.joined(separator: " ")) : shortcut.text).font(.system(size: 13, weight: .medium)).foregroundStyle(isRecording ? theme.glow : theme.words)
            .frame(minWidth: 70).padding(.horizontal, 12).frame(height: 28)
            .background(over ? theme.hover : theme.well, in: .rect(cornerRadius: 8, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(isRecording ? theme.glow : theme.line, lineWidth: isRecording ? 1.5 : 1) }
            .contentShape(.rect)
    }

    private func start() {
        recording(true)
        (hint, held, most) = (nil, [], HeldModifiers())
        watch = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            let now = HeldModifiers(event.modifierFlags)
            held = Self.order.filter(now.all.contains)
            if event.type == .flagsChanged {
                if now.all.count > most.all.count { most = now } else if now.all.isEmpty, !most.all.isEmpty { takeModifiers() }
                return event
            }
            if event.keyCode == 53 { end(); return nil }
            // Shift alone would block a capital letter everywhere. The F keys type nothing.
            let isF = Self.functionKeys[event.keyCode] != nil
            guard isF || held.contains(where: { $0 != "⇧" }) else { (hint, most) = ("Add ⌃ ⌥ or ⌘", HeldModifiers()); return nil }
            shortcut = Shortcut(key: Int(event.keyCode), name: Self.names[event.keyCode] ?? Self.functionKeys[event.keyCode] ?? (event.charactersIgnoringModifiers ?? "?").uppercased(), modifiers: held)
            end()
            return nil
        }
    }

    private func takeModifiers() {
        defer { most = HeldModifiers() }
        guard most.all != ["⇧"] else { return hint = "⇧ alone is for typing. Take ⌃ ⌥ or ⌘" }
        shortcut = Shortcut(modifiers: Self.order.filter(most.all.contains), side: most.left.isEmpty ? .right : most.right.isEmpty ? .left : .either)
        end()
    }

    private func end() {
        guard let old = watch else { return }
        NSEvent.removeMonitor(old)
        watch = nil
        recording(false)
    }

    private static let names: [UInt16: String] = [49: "Space", 36: "Return", 48: "Tab", 51: "Delete", 123: "←", 124: "→", 125: "↓", 126: "↑", 115: "Home", 119: "End", 116: "Page Up", 121: "Page Down"]
    private static let functionKeys: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]
}

extension HeldModifiers {
    public init(_ flags: NSEvent.ModifierFlags) { self.init(raw: flags.rawValue) }
}

/// One key, as on a keyboard.
struct KeyCap: View {
    @Environment(\.theme) private var theme
    let text: String
    var isLit = false

    var body: some View {
        Text(text).font(.system(size: text.count > 1 ? 14 : 22, weight: .medium, design: .rounded)).foregroundStyle(isLit ? theme.glow : theme.words)
            .padding(.horizontal, text.count > 1 ? 16 : 0).frame(minWidth: 54).frame(height: 54)
            .background {
                let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                shape.fill(theme.isNight ? Color(white: 0.17) : .white)
                    .overlay { shape.fill(LinearGradient(colors: [.white.opacity(theme.isNight ? 0.10 : 0), .black.opacity(theme.isNight ? 0.18 : 0.05)], startPoint: .top, endPoint: .bottom)) }
                    .overlay { shape.strokeBorder(isLit ? theme.glow.opacity(0.7) : theme.line, lineWidth: 1) }
                    .shadow(color: .black.opacity(theme.isNight ? 0.5 : 0.16), radius: 5, y: 3)
            }
            .shadow(color: isLit ? theme.glow.opacity(0.35) : .clear, radius: 10)
    }
}
