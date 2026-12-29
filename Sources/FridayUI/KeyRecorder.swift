import AppKit
import SwiftUI

/// Press it, then press the keys you want.
struct KeyRecorder: View {
    @Environment(\.theme) private var theme
    @Binding var shortcut: Shortcut
    /// Told to pause Friday's own shortcuts while you choose.
    let recording: (Bool) -> Void
    @State private var watch: Any?
    @State private var hint: String?

    var body: some View {
        Button { watch == nil ? start() : end() } label: {
            Text(watch == nil ? shortcut.text : hint ?? "Press keys").font(.system(size: 13, weight: .medium)).foregroundStyle(watch == nil ? theme.words : theme.glow)
                .frame(minWidth: 70).padding(.horizontal, 12).frame(height: 28)
                .background(theme.well, in: .rect(cornerRadius: 8, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(watch == nil ? theme.line : theme.glow, lineWidth: watch == nil ? 1 : 1.5) }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onDisappear(perform: end)
        .accessibilityLabel("Shortcut").accessibilityValue(shortcut.text)
    }

    private func start() {
        recording(true)
        hint = nil
        watch = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { end(); return nil }
            let flags = event.modifierFlags
            let held = [(NSEvent.ModifierFlags.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")].filter { flags.contains($0.0) }.map(\.1)
            // Shift alone would block a capital letter everywhere.
            guard held.contains(where: { $0 != "⇧" }) else { hint = "Add ⌃ ⌥ or ⌘"; return nil }
            let names: [UInt16: String] = [49: "Space", 36: "Return", 48: "Tab", 51: "Delete", 123: "←", 124: "→", 125: "↓", 126: "↑"]
            shortcut = Shortcut(key: Int(event.keyCode), name: names[event.keyCode] ?? (event.charactersIgnoringModifiers ?? "?").uppercased(), modifiers: held)
            end()
            return nil
        }
    }

    private func end() {
        guard let old = watch else { return }
        NSEvent.removeMonitor(old)
        watch = nil
        recording(false)
    }
}
