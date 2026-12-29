import Foundation

/// Shows Friday only what a draft needs: the chats in the list, whose chat is open, and the box to
/// write in. Messages, calls and Send are hidden. The names in here are WhatsApp's own, as they
/// were on 30 December 2026.
enum WhatsAppWindow {
    static let list = "ChatListView_TableView", title = "NavigationBar_HeaderViewButton"
    static let box = "ChatBar_ComposerTextView", voice = "ChatBar_VoiceMessageButton"

    static func onlyWhatIsNeeded<Handle>(_ window: Node<Handle>) -> Node<Handle> {
        // One thing, read again just before it is touched.
        if window.role != "AXWindow" { return part(window, boxIsEmpty: false) ?? Node(handle: window.handle, role: "AXGroup") }
        let all = everything(in: window)
        // The microphone is there only while the box is empty; with words in it, Send takes its place.
        let microphone = all.contains { $0.identifier == voice }
        let send = all.contains { $0.identifier.hasPrefix("ChatBar_") && $0.identifier.contains("Send") }
        var shown: [Node<Handle>] = []
        for node in all where node.identifier == list { shown += node.children.compactMap(row) }
        shown += all.filter { $0.identifier == title || $0.identifier == box || isSearch($0) }
            .compactMap { part($0, boxIsEmpty: microphone && !send) }
        return Node(handle: window.handle, role: "AXWindow", children: shown)
    }

    private static func everything<Handle>(in node: Node<Handle>) -> [Node<Handle>] { [node] + node.children.flatMap(everything) }

    static func isSearch<Handle>(_ node: Node<Handle>) -> Bool { node.subrole == "AXSearchField" }

    private static func part<Handle>(_ node: Node<Handle>, boxIsEmpty: Bool) -> Node<Handle>? {
        switch node.identifier {
        case title: return Node(handle: node.handle, role: "AXHeading", value: name(node.label))
        case box:
            // An empty box gives no answer. That counts as empty only if the microphone says so too.
            var field = Node(handle: node.handle, role: "AXTextArea", title: "Message", value: node.value ?? (boxIsEmpty ? "" : nil))
            field.focused = node.focused
            return field
        default:
            if isSearch(node) { return Node(handle: node.handle, role: "AXTextField", title: "Search", value: nil) }
            return row(node)
        }
    }

    /// A chat in the list. The open one is a text, the others are buttons; all of them explain themselves to VoiceOver.
    private static func row<Handle>(_ node: Node<Handle>) -> Node<Handle>? {
        guard ["AXButton", "AXStaticText"].contains(node.role), node.identifier.isEmpty, !node.help.isEmpty, !node.label.isEmpty else { return nil }
        return Node(handle: node.handle, role: "AXRow", title: name(node.label))
    }

    private static let extras: Set = [
        "pinned", "muted", "archived", "unread", "message", "messages", "mention", "mentions", "mentioned", "you", "online", "locked", "verified", "selected", "marked", "as",
    ]

    /// Takes off what WhatsApp adds after a name, such as ", 2 unread messages". Anything it doesn't
    /// know stays, and then the name fits nobody, which only makes Friday stop.
    static func name(_ label: String) -> String {
        var parts = plain(label).components(separatedBy: ", ")
        while parts.count > 1, let last = parts.last {
            let words = last.lowercased().split(separator: " ").map(String.init)
            guard !words.isEmpty, words.allSatisfy({ extras.contains($0) || $0.allSatisfy(\.isNumber) }), words.contains(where: extras.contains) else { break }
            parts.removeLast()
        }
        return parts.joined(separator: ", ")
    }

    /// Without the invisible marks that WhatsApp puts around names.
    static func plain(_ text: String) -> String {
        var kept = String.UnicodeScalarView()
        kept.append(contentsOf: text.unicodeScalars.filter { !$0.properties.isBidiControl })
        return String(kept)
    }
}
