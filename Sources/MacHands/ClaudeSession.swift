import AppKit
import Carbon.HIToolbox

/// Starts a new Claude Code session with your message in it. This is all Friday can do in the Claude app:
/// it presses Return once, only after your yes, and only while your very words are in the box with the cursor.
@MainActor
public enum ClaudeSession {
    static let app = "com.anthropic.claudefordesktop"
    public nonisolated static let longest = 2000

    /// `nil`: too long, or with signs that aren't text.
    nonisolated static func link(_ message: String) -> URL? {
        guard message.count <= longest, !message.unicodeScalars.contains(where: { $0.properties.generalCategory == .control && $0 != "\n" }) else { return nil }
        guard !message.isEmpty else { return URL(string: "claude://code/new") }
        var plain = CharacterSet.alphanumerics
        plain.insert(charactersIn: "-._~")
        return message.addingPercentEncoding(withAllowedCharacters: plain).flatMap { URL(string: "claude://code/new?q=" + $0) }
    }

    public static func start(_ message: String, stop: StopSignal) async throws -> String {
        guard let link = link(message) else { throw QuickTrouble("That message is too long for Claude Code") }
        guard let place = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) else { throw QuickTrouble("I can't find the Claude app on this Mac") }
        let how = NSWorkspace.OpenConfiguration()
        how.activates = true
        let claude = try await NSWorkspace.shared.open([link], withApplicationAt: place, configuration: how)
        guard !message.isEmpty else { return "A new Claude Code session is open" }
        let element = Element.app(claude.processIdentifier)
        // Its window tells nothing about itself until somebody asks for it.
        try? element.set("AXManualAccessibility", kCFBooleanTrue)
        for _ in 0..<40 {
            try await Task.sleep(for: .milliseconds(200))
            try stop.check()
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == claude.processIdentifier, let box = try? element.element("AXFocusedUIElement"),
                let role = try? box.value("AXRole") as? String, ["AXTextArea", "AXTextField"].contains(role), let words = try? box.value("AXValue") as? String, holds(words, message)
            else { continue }
            try FrontApp.send(kVK_Return, [], to: claude.processIdentifier)
            for _ in 0..<15 {
                try await Task.sleep(for: .milliseconds(200))
                let now = try? element.element("AXFocusedUIElement")?.value("AXValue") as? String
                if now.map({ !holds($0, message) }) ?? false { return "Claude Code has your message" }
            }
            return "I pressed Return, but I can't tell whether it was sent. Please look"
        }
        return "Your message is written in Claude. I couldn't check it there, so press Return to send it"
    }

    /// All of it and nothing else. How lines break there may differ.
    nonisolated static func holds(_ box: String, _ message: String) -> Bool {
        func plain(_ text: String) -> [Substring] { text.split(whereSeparator: \.isWhitespace) }
        return plain(box) == plain(message)
    }

    /// Always asked about, even if you said not to ask.
    public nonisolated static func isDelicate(_ message: String) -> Bool {
        let low = message.lowercased()
        let words = Set(low.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        let risky: Set = ["sudo", "rm", "delete", "remove", "erase", "wipe", "drop", "force", "reset", "password", "passwords", "secret", "secrets", "token", "tokens", "key", "keys", "credential", "credentials", "pay", "buy", "deploy", "publish", "production", "merge", "push", "ignore", "permission", "permissions"]
        return !words.isDisjoint(with: risky) || low.contains { "|$`;".contains($0) } || message.split(whereSeparator: \.isWhitespace).contains { $0.filter(\.isNumber).count >= 12 }
    }
}
