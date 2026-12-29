import FridayCore

/// One thing in a real window, as the Mac describes it.
struct Node<Handle> {
    var handle: Handle
    var role: String
    var subrole = ""
    var title = ""
    /// The Mac's own word for a label that isn't shown.
    var label = ""
    var value: String?
    var placeholder = ""
    var help = ""
    /// The app maker's own name for it. Never shown on the screen.
    var identifier = ""
    var focused = false
    var children: [Node] = []
}

/// Turns a real window into the plain list that the rest of Friday reads.
enum WindowReader {
    struct Found<Handle> {
        var item: Item
        var handle: Handle
    }

    /// `deep` also reads the boxes and buttons inside a row. In a chat list they'd only confuse.
    static func read<Handle>(_ node: Node<Handle>, deep: Bool = false) -> [Found<Handle>] {
        func read(_ node: Node<Handle>) -> [Found<Handle>] { Self.read(node, deep: deep) }
        guard let kind = kind(of: node) else { return node.children.flatMap(read) }
        // The red, yellow and green buttons, and the arrows of a scroll bar, belong to the window.
        if kind == .button, windowParts.contains(node.subrole) { return [] }
        let name = name(of: node, kind)
        // Something with no name can't be asked for, but what is inside it might be.
        if name.isEmpty, kind != .field, kind != .password { return node.children.flatMap(read) }
        // What is in a password box is never read.
        // A box that gives no answer stays `nil`: that isn't the same as empty.
        var value = kind == .field || kind == .display ? node.value : nil
        if kind == .checkbox { value = ["1": "on", "0": "off"][node.value ?? ""] }
        let inside = deep && kind == .row ? node.children.flatMap(read).filter { $0.item.kind != .text && $0.item.kind != .title } : []
        return [Found(item: Item(kind, name, value: value, focused: node.focused), handle: node.handle)] + inside
    }

    /// The kinds of things whose value is the words they hold.
    static let rolesWithWords: Set = ["AXStaticText", "AXHeading", "AXTextField", "AXTextArea", "AXSearchField", "AXComboBox"]

    private static let windowParts: Set = [
        "AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton", "AXToolbarButton",
        "AXIncrementArrow", "AXDecrementArrow", "AXIncrementPage", "AXDecrementPage",
    ]

    private static func kind<Handle>(of node: Node<Handle>) -> Item.Kind? {
        if node.subrole == "AXSecureTextField" { return .password }
        return switch node.role {
        case "AXButton", "AXMenuButton", "AXPopUpButton": .button
        case "AXStaticText": .text
        case "AXHeading": .title
        case "AXTextField", "AXTextArea", "AXSearchField", "AXComboBox": .field
        case "AXRow": .row
        case "AXLink": .link
        case "AXCheckBox", "AXSwitch": .checkbox
        case "AXRadioButton", "AXTab": .tab
        case "AXMenuItem": .menuitem
        case CalculatorWindow.display: .display
        default: nil
        }
    }

    private static func name<Handle>(of node: Node<Handle>, _ kind: Item.Kind) -> String {
        // For words on the screen, the words are the value.
        let shown = kind == .text || kind == .title ? node.value ?? "" : ""
        let own = [shown, node.title, node.label, node.placeholder, node.help].first { !$0.isEmpty }
        if let own { return own }
        guard kind == .row || kind == .title || kind == .link || kind == .button else { return "" }
        // A row is called after the first words inside it.
        return firstWords(in: node.children) ?? ""
    }

    private static func firstWords<Handle>(in nodes: [Node<Handle>]) -> String? {
        for node in nodes {
            if node.role == "AXStaticText", let words = [node.value ?? "", node.title, node.label].first(where: { !$0.isEmpty }) { return words }
            if let words = firstWords(in: node.children) { return words }
        }
        return nil
    }
}

extension Node {
    /// One line per thing, with what is in it further to the right.
    func outline(depth: Int = 0) -> String {
        var line = String(repeating: "  ", count: depth) + role
        for (name, words) in [("subrole", subrole), ("title", title), ("label", label), ("value", value ?? ""), ("help", help)] where !words.isEmpty {
            line += " \(name)=\(words.debugDescription)"
        }
        return ([line] + children.map { $0.outline(depth: depth + 1) }).joined(separator: "\n")
    }
}
