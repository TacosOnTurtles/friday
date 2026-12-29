import Foundation

/// Something that answers a written question: Claude, reached one way or another.
public protocol Brain: Sendable {
    /// Said to you, so you always know which one is in use.
    var name: String { get }
    func answer(system: String, prompt: String) async throws -> BrainAnswer
}

public struct BrainAnswer: Equatable, Sendable {
    public var text: String
    public var tokensIn: Int
    public var tokensOut: Int
    /// What it would cost at the API's prices, if known.
    public var dollars: Double?

    public init(text: String, tokensIn: Int = 0, tokensOut: Int = 0, dollars: Double? = nil) {
        self.text = text
        self.tokensIn = tokensIn
        self.tokensOut = tokensOut
        self.dollars = dollars
    }
}

/// What the planner needs to know about an app that its first screen doesn't show.
public struct AppGuide: Sendable {
    public let app: String
    let about: String

    public init(app: String, about: String) {
        self.app = app
        self.about = about
    }

    public static let chat = AppGuide(app: "Chat", about: """
        Chat is a messaging app. You can open a chat, type in it, and send what is typed. Nothing else.
        - field "Search" is always there. You never need to use it.
        - press row "NAME" opens the chat of that person or group, even if it is far down the list. Then title "NAME" shows.
        - An open chat has field "Message" and button "Send". After Send, the field is "" and the message shows as text.
        """)
}

/// Asks the AI once for a whole plan.
public struct Planner: Sendable {
    /// Exactly what goes to the AI. Nothing else is sent.
    public struct Sent: Equatable, Sendable, CustomStringConvertible {
        public let system: String
        public let prompt: String
        public var description: String { "INSTRUCTIONS\n\n\(system)\n\nREQUEST\n\n\(prompt)\n" }
    }

    public enum Reply: Equatable, Sendable {
        case plan(Plan)
        /// Something is missing, so the AI has a question for you.
        case need(String)
        case cannot(String)
    }

    /// A question the AI had, and what you said.
    public struct Exchange: Equatable, Sendable {
        public let question: String
        public let answer: String

        public init(question: String, answer: String) {
            self.question = question
            self.answer = answer
        }
    }

    public let brain: any Brain
    public let guide: AppGuide

    public init(brain: any Brain, guide: AppGuide) {
        self.brain = brain
        self.guide = guide
    }

    /// Only your words and the names of the buttons and boxes. Not the names in lists,
    /// not messages, not what is typed anywhere, and no picture.
    public func request(_ words: String, exchanges: [Exchange] = [], on screen: Screen) -> Sent {
        var prompt = "The user said: \(quoted(words))\n"
        for exchange in exchanges {
            prompt += "You asked: \(quoted(exchange.question))\nThe user answered: \(quoted(exchange.answer))\n"
        }
        let shown = screen.items.filter { [.button, .field, .link, .tab, .checkbox, .menuitem].contains($0.kind) }
        prompt += "\nThe app is \(quoted(guide.app)). On its screen now:\n"
        prompt += shown.map { "\($0.kind.rawValue) \(quoted($0.name))" }.joined(separator: "\n")
        return Sent(system: Self.instructions + "\n\n" + guide.about, prompt: prompt)
    }

    /// Throws `PlanRefused` if the AI's plan can't be read. It isn't asked again.
    public func ask(_ sent: Sent) async throws -> (reply: Reply, answer: BrainAnswer) {
        let answer = try await brain.answer(system: sent.system, prompt: sent.prompt)
        return (try Self.read(answer.text), answer)
    }

    static func read(_ text: String) throws -> Reply {
        var lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        // Some answers come wrapped as code.
        if lines.count > 2, lines[0].hasPrefix("```"), lines[lines.count - 1] == "```" { lines = Array(lines.dropFirst().dropLast()) }
        if lines.count == 1 {
            if let question = Plan.oneQuote(after: "need", in: lines[0]) { return .need(question) }
            if let why = Plan.oneQuote(after: "cannot", in: lines[0]) { return .cannot(why) }
        }
        return .plan(try Plan(reading: lines.joined(separator: "\n")))
    }

    static let instructions = """
        You write plans for a program that uses a Mac app for the user. The program runs your plan line by line and checks every step. It asks the user itself before anything is sent, so you never ask for that.

        Answer with one of these three, and nothing else. No explanation, no code marks.
        1. A plan.
        2. need "question": only if something is missing that you can't know, such as who or what to say. One short question.
        3. cannot "reason": if this app can't do it.

        A plan has one step per line:
        open "App"
        press KIND "name"
        type field "name" "text"
        done "what was done"
        And checks:
        see KIND "name"
        see KIND "name" = "value"
        gone KIND "name"
        KIND is row, button, field, title or text. Inside quotes, write " as \\" and \\ as \\\\.

        Rules:
        - The first line is open. The last line is done.
        - After every open, press and type, the next line is a check that proves it worked.
        - After pressing a row, check its title before you type.
        - Spell people's names as the user did. Never guess who "her" or "my boss" is: use need.
        - If the user names somebody, use that name. The program finds them, or says so if they aren't there.
        - Write the message as the user would send it: "tell Nora I'm late" is the message "I'm late". If they gave exact words, use exactly those. Keep their language. Add nothing.
        - If they say to type or draft it, or not to send it, don't press Send.
        - For two people, do one after the other in the same plan.

        Example, for "tell Nora I'm late":
        open "Chat"
        see field "Search"
        press row "Nora"
        see title "Nora"
        type field "Message" "I'm late"
        see field "Message" = "I'm late"
        press button "Send"
        see field "Message" = ""
        see text "I'm late"
        done "Sent to Nora."
        """
}
