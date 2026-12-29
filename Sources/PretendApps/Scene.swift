import FridayCore

/// A situation to try the Maya task in. Some should work, and some should make Friday stop.
public enum Scene: String, CaseIterable, Sendable {
    case onscreen, moved, faraway, archived, slow
    case two, missing, dead, wrong, draft
    case send, deadsend, stray

    public var about: String {
        switch self {
        case .onscreen: "Maya is on the screen"
        case .moved: "Maya has moved further down"
        case .faraway: "Maya is far off the screen, among 60 chats"
        case .archived: "Maya is not in the list, and only search finds her"
        case .slow: "the app takes a second to react"
        case .two: "there are two Mayas, and one is off the screen"
        case .missing: "there is no Maya, only Maya's mum"
        case .dead: "pressing does nothing"
        case .wrong: "Tom's chat opens instead of Maya's"
        case .draft: "you already started a message to Maya"
        case .send: "Friday asks you, then sends"
        case .deadsend: "the Send button does nothing"
        case .stray: "the plan goes to Tom, but the permit is for Maya"
        }
    }

    public var shouldWork: Bool {
        switch self {
        case .onscreen, .moved, .faraway, .archived, .slow, .send: true
        case .two, .missing, .dead, .wrong, .draft, .deadsend, .stray: false
        }
    }

    /// The name of its plan, in the `plans` folder.
    public var plan: String {
        switch self {
        case .send, .deadsend: "send-maya"
        case .stray: "send-tom"
        default: "message-maya"
        }
    }

    /// What this task may touch. Only the plans that send may ask to send.
    public var permit: Permit {
        var permit = Permit(app: "Chat", people: ["Maya"], actions: [.press, .type])
        if plan != "message-maya" { permit.actions.insert(.risky(.send)) }
        return permit
    }

    /// A fresh app in this situation.
    public func makeApp() throws -> PretendChat {
        let friends: [PretendChat.Chat] = ["Ana", "Tom", "Ben", "Cleo", "Dev", "Eli", "Fay"]
        let many = (1...59).map { PretendChat.Chat("Friend \($0)") }
        let app: PretendChat
        switch self {
        case .onscreen, .dead, .wrong, .draft, .send, .deadsend, .stray: app = PretendChat(["Maya"] + friends)
        case .moved, .slow: app = PretendChat(friends + ["Maya"])
        case .faraway: app = PretendChat(many + ["Maya"])
        case .archived: app = PretendChat(friends + [PretendChat.Chat("Maya", onlyInSearch: true)])
        case .two: app = PretendChat(["Maya"] + friends + ["Maya"])
        case .missing: app = PretendChat(friends + ["Maya's mum"])
        }
        switch self {
        case .slow: app.delay = .seconds(1)
        case .dead: app.ignoredPresses = .max
        case .deadsend: app.sendIsDead = true
        case .wrong: app.opensInstead = "Tom"
        case .draft: try app.startDraft("Sorry about", to: "Maya")
        default: break
        }
        return app
    }
}

extension PretendChat {
    /// As if you had typed this yourself earlier.
    fileprivate func startDraft(_ text: String, to name: String) throws {
        guard let row = screen.items.first(where: { $0.kind == .row && $0.name == name })?.id else { throw Refusal.notOnScreen }
        try press(row)
        guard let box = screen.items.first(where: { $0.name == "Message" })?.id else { throw Refusal.notOnScreen }
        try type(text, into: box)
    }
}
