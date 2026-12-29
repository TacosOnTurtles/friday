import FridayCore
import Testing

@testable import MacHands

private func node(_ role: String, _ children: [Node<Int>]) -> Node<Int> { node(role, "", children) }

private func node(_ role: String, _ title: String = "", value: String? = nil, _ children: [Node<Int>] = []) -> Node<Int> {
    Node(handle: 0, role: role, title: title, value: value, children: children)
}

private func list(_ node: Node<Int>) -> String { Screen(WindowReader.read(node).map(\.item)).description }

@Test func aChatWindowComesOutAsThePlainList() {
    var search = node("AXTextField", value: "")
    search.subrole = "AXSearchField"
    search.label = "Search"
    var message = node("AXTextField", value: "Hi")
    message.placeholder = "Message"
    var close = node("AXButton")
    close.subrole = "AXCloseButton"
    close.label = "close button"
    let maya = node("AXRow", [node("AXCell", [node("AXStaticText", value: "Maya"), node("AXStaticText", value: "10:32")])])
    let window = node("AXWindow", "Friday Practice", [
        close,
        node("AXGroup", [search, node("AXScrollArea", [node("AXTable", [maya])])]),
        node("AXHeading", value: "Maya"),
        node("AXStaticText", value: "Are we still on?"),
        message, node("AXButton", "Send"),
    ])
    #expect(list(window) == """
        field "Search" = ""
        row "Maya"
        title "Maya"
        text "Are we still on?"
        field "Message" = "Hi"
        button "Send"
        """)
}

/// Laid out as the real Calculator was on 30 December 2026.
private func calculator(_ shown: String...) -> Node<Int> {
    let areas = shown.map { node("AXScrollArea", [node("AXStaticText", value: $0)]) }
    let keys = (0...9).map { node("AXButton", "\($0)") } + [node("AXButton", "Equals")]
    let history = node("AXScrollArea", [node("AXStaticText", value: "99")])
    return node("AXWindow", "Calculator", [node("AXGroup", [history]), node("AXGroup", areas + keys)])
}

@Test func calculatorsDisplaysGetNamesAndPlainNumbers() {
    func shown(_ window: Node<Int>) -> [Item] { WindowReader.read(CalculatorWindow.named(window, separator: ",")).map(\.item).filter { $0.kind == .display } }
    #expect(shown(calculator("\u{200E}12,345 - 6")) == [Item(.display, "Input", value: "12345−6")])
    #expect(shown(calculator("\u{200E}48×12", "\u{200E}576")) == [Item(.display, "Input", value: "48×12"), Item(.display, "Result", value: "576")])
    #expect(shown(calculator("1", "2", "3")) == [], "a layout it doesn't know is not guessed at")
}

private func notes(_ boxes: Int = 1, value: String? = "") -> Node<Int> {
    let mine = node("AXRow", [node("AXCell", [node("AXStaticText", value: "Secret plan"), node("AXButton", "New Note")])])
    var box = node("AXTextArea", value: value, [node("AXLink", "secret.example"), node("AXCheckBox", "Secret task")])
    box.label = "Secret title"
    return node("AXWindow", "Secret title", [
        node("AXTable", [mine]), node("AXToolbar", [node("AXButton", "New Note"), node("AXButton", "Delete"), node("AXButton", "Share")]),
        node("AXScrollArea", Array(repeating: box, count: boxes)),
    ])
}

@Test func notesShowsOnlyTheNewNoteButtonAndTheBox() {
    func shown(_ window: Node<Int>) -> [Item] { WindowReader.read(NotesWindow.onlyWhatIsNeeded(window)).map(\.item) }
    #expect(shown(notes(value: "It’s “done”\n")) == [Item(.button, "New Note"), Item(.field, "Note", value: "It's \"done\"")])
    #expect(shown(notes(2)) == [Item(.button, "New Note")], "it doesn't guess between two boxes")
    #expect(shown(notes(value: nil)) == [Item(.button, "New Note")], "a box that gives no answer isn't an empty one")
    let outline = NotesWindow.outline(notes(value: "Secret words"))
    #expect(!outline.contains("Secret") && !outline.contains("secret") && outline.contains("Delete"))
}

@Test func aPasswordIsNeverRead() {
    var box = node("AXTextField", "Password", value: "hunter2")
    box.subrole = "AXSecureTextField"
    let found = WindowReader.read(box)
    #expect(found.map(\.item) == [Item(.password, "Password")])
    #expect(!list(box).contains("hunter2"))
}

@Test func anUnnamedButtonIsLeftOutButWhatIsInsideIsNot() {
    #expect(WindowReader.read(node("AXButton")).isEmpty)
    #expect(list(node("AXButton", [node("AXStaticText", value: "Pin")])) == #"button "Pin""#)
}
