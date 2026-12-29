/// What is on the screen at one moment, from top to bottom.
///
/// Printing it gives one line per thing:
///
///     field "Search" = ""
///     row "Maya"
///     button "Send"
public struct Screen: Equatable, Sendable {
    public var items: [Item]

    public init(_ items: [Item]) {
        self.items = items
    }
}

/// One thing on the screen.
public struct Item: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case text, button, row, field
        /// The heading of what is open, such as the name above a chat.
        /// It is not `text`, because a message can say anything.
        case title
        case link, tab, checkbox, menuitem
        /// A part that shows what the app worked out, such as a calculator's result.
        case display
        /// A box for a password. Friday never types in one.
        case password
    }

    public var kind: Kind
    public var name: String
    /// What it holds, such as the words typed in a field.
    /// `nil` means it never holds anything. `""` means it is empty now.
    public var value: String?
    /// Which real thing this is. Two rows can both be called Maya, but they
    /// never share an id. `nil` means there is nothing here to press or type in.
    public var id: Int?
    /// Whether a key press would go to it.
    public var focused: Bool

    public init(_ kind: Kind, _ name: String, value: String? = nil, id: Int? = nil, focused: Bool = false) {
        self.focused = focused
        self.kind = kind
        self.name = name
        self.value = value
        self.id = id
    }
}

extension Screen: CustomStringConvertible {
    public var description: String {
        items.isEmpty ? "(nothing on the screen)" : items.map(\.description).joined(separator: "\n")
    }
}

extension Item: CustomStringConvertible {
    public var description: String {
        let start = "\(kind.rawValue) \(quoted(name))"
        return value.map { "\(start) = \(quoted($0))" } ?? start
    }
}

/// Puts text in quotes so that it always stays on one line and inside them,
/// whatever it contains. Other people write chat names and messages.
func quoted(_ text: String) -> String {
    var out = "\""
    for scalar in text.unicodeScalars {
        switch scalar {
        case "\"": out += "\\\""
        case "\\": out += "\\\\"
        case "\n": out += "\\n"
        case "\t": out += "\\t"
        default:
            if isControl(scalar) {
                out += "\\u{\(String(scalar.value, radix: 16))}"
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
    }
    return out + "\""
}

/// Tabs, new lines of every sort, and other characters that act instead of showing.
func isControl(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar.properties.generalCategory {
    case .control, .lineSeparator, .paragraphSeparator: true
    default: false
    }
}
