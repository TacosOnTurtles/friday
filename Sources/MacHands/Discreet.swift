import Foundation

/// Describes a window that is full of private words without giving any of them away.
///
/// Words are shown only if every one of them is on a short list of words that apps put
/// on their own buttons. Of anything else you get only how long it is and its commas.
enum Discreet {
    private static let harmless: Set = [
        "a", "add", "all", "and", "app", "archived", "attach", "attachment", "back", "bar", "box", "business", "button", "call", "calls", "camera",
        "cancel", "cell", "channel", "channels", "chat", "chats", "clear", "close", "collection", "communities", "community", "compose", "composer", "contact", "contacts",
        "container", "content", "conversation", "delete", "details", "document", "edit", "emoji", "favorite", "favorites", "favourites", "field", "file", "files",
        "filter", "filters", "for", "forward", "group", "groups", "header", "help", "hide", "image", "info", "input", "item", "label", "link", "list", "locked",
        "main", "media", "menu", "message", "messages", "meta", "microphone", "more", "navigation", "new", "of", "open", "options", "or", "panel", "photo", "photos", "picker", "pinned",
        "play", "plus", "profile", "read", "record", "recording", "reply", "row", "scroll", "search", "section", "select", "send", "settings", "share", "show", "sidebar", "star", "starred",
        "start", "status", "sticker", "stickers", "tab", "table", "text", "the", "title", "to", "toggle", "toolbar", "type", "unread", "updates", "video", "view", "voice",
        "whatsapp", "whats", "window", "with", "you", "your", "ax", "ui", "id", "identifier", "wa",
        "archive", "at", "bubble", "in", "is", "last", "mention", "mentioned", "missed", "mute", "muted", "no", "not", "on", "online", "pin", "result", "results", "seen", "selected",
        "today", "typing", "unmute", "unpin", "verified", "was", "yesterday",
    ]

    static func words(_ text: String) -> String {
        guard !text.isEmpty else { return "none" }
        // "chatListRow" and "chat_list_row" are three words.
        var split = ""
        for letter in text {
            if letter.isUppercase, split.last?.isLowercase == true { split += " " }
            split.append(letter)
        }
        let parts = split.split { !$0.isLetter && !$0.isNumber }.map { $0.lowercased() }
        if !parts.isEmpty, parts.allSatisfy(harmless.contains) { return "\"" + text.filter { $0.isASCII && !$0.isNewline } + "\"" }
        return "(\(text.count) letters, \(parts.count) words, \(text.filter { $0 == "," }.count) commas)"
    }

    /// What an app adds after a name: the part after each comma, if it is all harmless. Numbers become N.
    static func endings(_ label: String) -> String {
        label.components(separatedBy: ", ").dropFirst().map { part in
            let words = part.split { !$0.isLetter && !$0.isNumber }.map { $0.lowercased() }
            guard !words.isEmpty, words.allSatisfy({ harmless.contains($0) || $0.allSatisfy(\.isNumber) }) else { return "?" }
            return words.map { $0.allSatisfy(\.isNumber) ? "N" : $0 }.joined(separator: " ")
        }.joined(separator: ", ")
    }

    /// `about` is asked for each thing, and told whether it is a box to type in.
    static func outline<Handle>(_ node: Node<Handle>, depth: Int = 0, about: (Handle, Bool) -> String = { _, _ in "" }) -> String {
        var line = String(repeating: "  ", count: depth) + AppCount.safe(node.role)
        if !node.subrole.isEmpty { line += "/" + AppCount.safe(node.subrole) }
        for (name, text) in [("title", node.title), ("label", node.label), ("value", node.value ?? ""), ("placeholder", node.placeholder), ("help", node.help), ("id", node.identifier)] where !text.isEmpty {
            line += " \(name)=\(words(text))"
        }
        let more = about(node.handle, ["AXTextField", "AXTextArea", "AXSearchField", "AXComboBox"].contains(node.role))
        if !more.isEmpty { line += "  " + more }
        return ([line] + node.children.map { outline($0, depth: depth + 1, about: about) }).joined(separator: "\n")
    }
}
