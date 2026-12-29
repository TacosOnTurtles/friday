import Foundation
import FridayCore

/// A chat app that exists only in memory, to practise on.
/// Nothing typed here reaches a real person.
///
/// It has a search box and a chat list that shows only a few rows at a time.
/// Opening a chat shows its title, its messages, a message box and a Send button.
/// It can also misbehave, as real apps do: see `delay` and `ignoredPresses`.
public final class PretendChat {
    public struct Chat: ExpressibleByStringLiteral, Sendable {
        let name: String
        var messages: [String]
        /// Not in the list, like an archived chat. Only search finds it.
        let onlyInSearch: Bool
        fileprivate(set) var id = 0
        /// What is typed but not sent. Each chat keeps its own.
        fileprivate(set) var draft = ""

        public init(_ name: String, messages: [String] = [], onlyInSearch: Bool = false) {
            self.onlyInSearch = onlyInSearch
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

    public enum Refusal: Error, Equatable {
        case notOnScreen
        case notAField
        case noSuchApp
    }

    private static let searchBox = 1
    private static let messageBox = 2
    private static let sendButton = 3
    private static let firstChat = 100

    private let rows: Int
    private var chats: [Chat]
    private var firstRow = 0
    private var searchText = ""
    /// What the list is narrowed to. When the app is slow, this lags behind the search box.
    private var filter = ""
    private var openChat: Int?

    /// Every message that was sent, so a test can prove that none was.
    public private(set) var sent: [Sent] = []

    /// What is typed but not sent, in chats that have any.
    public var drafts: [Sent] {
        chats.filter { !$0.draft.isEmpty }.map { Sent(to: $0.name, text: $0.draft) }
    }

    /// How long the app takes to react to a press or to show search results.
    /// Until then the old screen stays, as in a slow real app.
    public var delay: Duration = .zero

    /// How many of the next presses do nothing, with no error. Use `.max` for a dead button.
    public var ignoredPresses = 0

    /// The Send button does nothing, with no error.
    public var sendIsDead = false

    /// The name of a chat that opens instead of the one that is pressed.
    public var opensInstead: String?

    /// What the message box and the Send button are called. An update can change that.
    public var messageName = "Message"
    public var sendName = "Send"
    /// What the app is called, and the only chat where Friday can see its Send button. `nil` means in all.
    public var appName = "Chat"
    public var showsSendOnlyIn: String?

    public private(set) var now: Duration = .zero
    private var waiting: [(due: Duration, change: (PretendChat) -> Void)] = []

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
            items.append(Item(.field, messageName, value: chat.draft, id: Self.messageBox))
            if showsSendOnlyIn == nil || showsSendOnlyIn == chat.name { items.append(Item(.button, sendName, id: Self.sendButton)) }
        }
        return Screen(items)
    }

    private var found: [Chat] {
        filter.isEmpty ? chats.filter { !$0.onlyInSearch } : chats.filter { $0.name.localizedCaseInsensitiveContains(filter) }
    }

    // MARK: Time

    /// Lets time pass. It is made-up time, so tests don't really wait.
    public func wait(_ time: Duration) {
        now += time
        while let next = waiting.first, next.due <= now {
            waiting.removeFirst()
            next.change(self)
        }
    }

    private func afterDelay(_ change: @escaping (PretendChat) -> Void) {
        waiting.append((now + delay, change))
        wait(.zero)
    }

    // MARK: What you can do to it

    /// Moves the chat list by one windowful. At either end it stays put.
    public func scroll(_ direction: ScrollDirection) {
        let last = max(0, found.count - rows)
        firstRow = min(max(0, firstRow + (direction == .down ? rows : -rows)), last)
    }

    /// It is always open already.
    public func open(_ name: String) throws {
        guard name == appName else { throw Refusal.noSuchApp }
    }

    /// Return sends what is typed. Escape does nothing here.
    public func key(_ key: Step.Key) {
        if key == .enter { afterDelay { $0.send() } }
    }

    public func press(_ id: Int) throws {
        try mustBeOnScreen(id)
        guard ignoredPresses == 0 else {
            ignoredPresses -= 1
            return
        }
        if id == Self.sendButton {
            if !sendIsDead { afterDelay { $0.send() } }
        } else if chats.contains(where: { $0.id == id }) {
            let other = chats.first { $0.name == opensInstead }?.id
            afterDelay { $0.openChat = other ?? id }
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
            let text = searchText
            afterDelay {
                $0.filter = text
                $0.firstRow = 0
            }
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

extension PretendChat: TargetApp {
    public func look() -> Screen { screen }
}
