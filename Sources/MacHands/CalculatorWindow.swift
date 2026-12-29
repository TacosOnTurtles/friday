import Foundation

/// Gives Calculator's displays a name and plain numbers, because the app does neither.
///
/// Its numbers sit in small scrolling parts beside the buttons. With one, it is what you
/// pressed. With two, the upper one is the sum and the lower one its result.
enum CalculatorWindow {
    static let display = "FridayDisplay"

    static func named<Handle>(_ node: Node<Handle>, separator: String = Locale.current.groupingSeparator ?? ",") -> Node<Handle> {
        var node = node
        // The history at the side has numbers too, but no keypad.
        guard node.children.filter({ $0.role == "AXButton" }).count > 10 else {
            node.children = node.children.map { named($0, separator: separator) }
            return node
        }
        let places = node.children.indices.filter { node.children[$0].role == "AXScrollArea" }
        guard (1...2).contains(places.count) else { return node }
        for (place, name) in zip(places, ["Input", "Result"]) {
            let area = node.children[place]
            node.children[place] = Node(handle: area.handle, role: display, title: name, value: plain(words(in: area), separator))
        }
        return node
    }

    private static func words<Handle>(in node: Node<Handle>) -> String {
        node.role == "AXStaticText" ? node.value ?? "" : node.children.map(words).joined()
    }

    /// No hidden marks, no spaces, no thousands commas, and one sort of minus.
    static func plain(_ text: String, _ separator: String) -> String {
        var kept = String.UnicodeScalarView()
        kept.append(contentsOf: text.unicodeScalars.filter { $0.properties.generalCategory != .format && !$0.properties.isWhitespace })
        return String(kept).replacing(separator, with: "").replacing("-", with: "−").replacing("*", with: "×").replacing("/", with: "÷")
    }
}
