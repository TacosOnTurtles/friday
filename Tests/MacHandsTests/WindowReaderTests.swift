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
