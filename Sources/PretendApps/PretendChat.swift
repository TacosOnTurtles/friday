import Foundation
import FridayCore

/// A chat app that exists only in memory, to practise on.
/// Nothing typed here reaches a real person.
///
/// It has a search box and a chat list that shows only a few rows at a time.
/// Opening a chat shows its title, its messages, a message box and a Send button.
public final class PretendChat {
    public struct Chat: ExpressibleByStringLiteral, Sendable {
        let name: String
        var messages: [String]
        fileprivate(set) var id = 0
        /// What is typed but not sent. Each chat keeps its own.
        fileprivate(set) var draft = ""

        public init(_ name: String, messages: [String] = []) {
            self.name = name
            self.messages = messages
        }

        public init(stringLiteral name: String) {
            self.init(name)
        }
    }

    public struct Sent: Equatable, Sendable {
        public let to: String
        public let text: String

        public init(to: String, text: String) {
            self.to = to
            self.text = text
        }
    }

    public enum Direction { case up, down }

    public enum Refusal: Error, Equatable {
        case notOnScreen
        case notAField
    }

    private static let searchBox = 1
    private static let messageBox = 2
    private static let sendButton = 3
    private static let firstChat = 100

    private let rows: Int
    private var chats: [Chat]
    private var firstRow = 0
    private var searchText = ""
    private var openChat: Int?

    /// Every message that was sent, so a test can prove that none was.
    public private(set) var sent: [Sent] = []

    /// `chats` is the list from top to bottom. `rows` is how many fit at once.
    public init(_ chats: [Chat], rows: Int = 5) {
        self.rows = rows
        self.chats = chats.enumerated().map { place, chat in
            var chat = chat
            chat.id = Self.firstChat + place
            return chat
        }
    }

    // MARK: What is on the screen

    public var screen: Screen {
        var items = [Item(.field, "Search", value: searchText, id: Self.searchBox)]
        items += found.dropFirst(firstRow).prefix(rows).map { Item(.row, $0.name, id: $0.id) }
        if let chat = chats.first(where: { $0.id == openChat }) {
            items.append(Item(.title, chat.name))
            items += chat.messages.map { Item(.text, $0) }
            items.append(Item(.field, "Message", value: chat.draft, id: Self.messageBox))
            items.append(Item(.button, "Send", id: Self.sendButton))
        }
        return Screen(items)
    }

    private var found: [Chat] {
        searchText.isEmpty ? chats : chats.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    // MARK: What you can do to it

    /// Moves the chat list by one windowful. At either end it stays put.
    public func scroll(_ direction: Direction) {
        let last = max(0, found.count - rows)
        firstRow = min(max(0, firstRow + (direction == .down ? rows : -rows)), last)
    }

    public func press(_ id: Int) throws {
        try mustBeOnScreen(id)
        if id == Self.sendButton {
            send()
        } else if chats.contains(where: { $0.id == id }) {
            openChat = id
        }
    }

    /// Adds to what is already in the box, as a keyboard does.
    public func type(_ text: String, into id: Int) throws {
        try edit(id) { $0 += text }
    }

    public func clear(_ id: Int) throws {
        try edit(id) { $0 = "" }
    }

    private func edit(_ id: Int, _ change: (inout String) -> Void) throws {
        try mustBeOnScreen(id)
        if id == Self.searchBox {
            change(&searchText)
            firstRow = 0
        } else if id == Self.messageBox, let place = chats.firstIndex(where: { $0.id == openChat }) {
            change(&chats[place].draft)
        } else {
            throw Refusal.notAField
        }
    }

    /// Sends what is typed. As in real chat apps, that chat moves to the top.
    private func send() {
        guard let place = chats.firstIndex(where: { $0.id == openChat }), !chats[place].draft.isEmpty else { return }
        var chat = chats.remove(at: place)
        sent.append(Sent(to: chat.name, text: chat.draft))
        chat.messages.append(chat.draft)
        chat.draft = ""
        chats.insert(chat, at: 0)
    }

    private func mustBeOnScreen(_ id: Int) throws {
        guard screen.items.contains(where: { $0.id == id }) else { throw Refusal.notOnScreen }
    }
}
