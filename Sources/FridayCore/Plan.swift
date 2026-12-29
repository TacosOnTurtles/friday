/// The steps of one task, in order. See `Plan.init(reading:)` for the written form.
public struct Plan: Equatable, Sendable {
    public struct Line: Equatable, Sendable {
        /// Where it is in the written plan, counting from 1.
        public let number: Int
        public let step: Step
    }

    public let lines: [Line]
}

/// A thing to look for on the screen.
public struct Target: Equatable, Sendable {
    public var kind: Item.Kind
    public var name: String

    public init(_ kind: Item.Kind, _ name: String) {
        self.kind = kind
        self.name = name
    }
}

public enum Step: Equatable, Sendable {
    public enum Key: String, CaseIterable, Sendable {
        case enter = "Return"
        case escape = "Escape"
    }

    case open(app: String)
    case press(Target)
    /// Press it if it is there, such as a pop-up that only sometimes shows.
    case maybePress(Target)
    case type(field: String, text: String)
    case key(Key)
    case ask(String)
    case confirm(String)
    case done(String)

    /// Checks. They only look.
    case see(Target, value: String?)
    case gone(Target)
}

extension Step {
    var isCheck: Bool {
        switch self {
        case .see, .gone: true
        case .open, .press, .maybePress, .type, .key, .ask, .confirm, .done: false
        }
    }

    /// Whether it does something to the app, so its result must be checked.
    var changesSomething: Bool {
        switch self {
        case .open, .press, .maybePress, .type, .key: true
        case .ask, .confirm, .done, .see, .gone: false
        }
    }
}

extension Target: CustomStringConvertible {
    public var description: String { "\(kind.rawValue) \(quoted(name))" }
}

/// Prints the step the way it is written in a plan.
extension Step: CustomStringConvertible {
    public var description: String {
        switch self {
        case .open(let app): "open \(quoted(app))"
        case .press(let target): "press \(target)"
        case .maybePress(let target): "maybe press \(target)"
        case .type(let field, let text): "type field \(quoted(field)) \(quoted(text))"
        case .key(let key): "key \(quoted(key.rawValue))"
        case .ask(let question): "ask \(quoted(question))"
        case .confirm(let what): "confirm \(quoted(what))"
        case .done(let summary): "done \(quoted(summary))"
        case .see(let target, let value?): "see \(target) = \(quoted(value))"
        case .see(let target, nil): "see \(target)"
        case .gone(let target): "gone \(target)"
        }
    }
}
