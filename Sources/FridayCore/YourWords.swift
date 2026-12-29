/// The permit, made by code from what you said. The AI's plan can ask for less than
/// this, never more, and text on the screen has no say in it at all.
extension Permit {
    /// Apps where Friday may type but not send, whatever you say.
    static let draftsOnly = ["WhatsApp"]

    public init(yourWords words: String, plan: Plan, app: String) {
        // Only people you named yourself. A name the AI got anywhere else is left out.
        var people: [String] = []
        for line in plan.lines {
            for name in line.step.people where mightBe(words, name) && !people.contains(where: { sameName($0, name) }) {
                people.append(name)
            }
        }
        var actions: Set<Action> = [.press, .type]
        if SendingWords.ask(for: words), !Self.draftsOnly.contains(where: { sameName($0, app) }) { actions.insert(.risky(.send)) }
        self.init(app: app, people: people, actions: actions)
    }
}

extension Step {
    fileprivate var people: [String] {
        switch self {
        case .press(let target), .maybePress(let target), .check(.see(let target, _)), .check(.gone(let target)):
            target.kind == .row || target.kind == .title ? [target.name] : []
        case .open, .type, .key, .read, .ask, .done: []
        }
    }
}

/// Whether you asked for something to be sent. Friday still asks before it sends.
/// If it isn't clear, the answer is no, and the message is only typed.
enum SendingWords {
    private static let send: Set = [
        "send", "tell", "message", "text", "dm", "ping", "ask", "reply", "answer", "say", "write", "remind",
        "invite", "wish", "thank", "inform", "warn", "congratulate", "let", "forward", "share",
        // Hindi and Marathi, in Latin letters and in their own.
        "bolo", "bol", "bolna", "batao", "bata", "batana", "bhejo", "bhej", "bhejna", "pucho", "puch", "puchna", "sang", "sanga", "pathav", "vichar",
        "बोलो", "बोल", "बताओ", "बता", "भेजो", "भेज", "पूछो", "पूछ", "सांग", "सांगा", "पाठव", "विचार",
    ]
    private static let notSend = [
        "draft", "don t send", "dont send", "do not send", "not send", "without sending", "never send", "don t text", "dont text",
        "mat bhejo", "mat bhejna", "pathavu nako", "मत भेजो", "पाठवू नको",
    ]

    static var all: [String] { Array(send) + notSend.flatMap { $0.split(separator: " ").map(String.init) } }

    static func ask(for words: String) -> Bool {
        let words = Words(words)
        if notSend.contains(where: { words.hold(folded($0)) }) { return false }
        let send = Set(send.map(folded))
        return words.list.contains { send.contains($0) }
    }
}
