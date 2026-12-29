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
    }

    public var kind: Kind
    public var name: String
    /// What it holds, such as the words typed in a field.
    /// `nil` means it never holds anything. `""` means it is empty now.
    public var value: String?

    public init(_ kind: Kind, _ name: String, value: String? = nil) {
        self.kind = kind
        self.name = name
        self.value = value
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
            switch scalar.properties.generalCategory {
            case .control, .lineSeparator, .paragraphSeparator:
                out += "\\u{\(String(scalar.value, radix: 16))}"
            default:
                out.unicodeScalars.append(scalar)
            }
        }
    }
    return out + "\""
}
