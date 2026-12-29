import Testing

@testable import MacHands

@Test func aCountHoldsNoNamesOrMessages() {
    let secret = "Zanzibar"
    func node(_ role: String, _ children: [Node<Int>] = []) -> Node<Int> {
        var node = Node(handle: 0, role: role)
        (node.title, node.label, node.value, node.placeholder, node.help, node.subrole) = (secret, secret, secret, secret, secret, secret)
        node.children = children
        return node
    }
    let roles = ["AXButton", "AXStaticText", "AXHeading", "AXRow", "AXTextField", "AXLink", secret, "AX" + secret + " said hi"]
    let count = AppCount(node("AXWindow", roles.map { node($0) } + [node("AXButton")]))
    var everything = count.description
    dump(count, to: &everything)
    #expect(!everything.contains(secret))
    #expect(count.roles["AXButton"] == .init(all: 2, named: 2))
    #expect(count.roles["other"]?.all == 2)
    #expect(count.sameName == 2)
}

@Test func aNamelessButtonIsCountedAsNameless() {
    let count = AppCount(Node(handle: 0, role: "AXWindow", children: [Node(handle: 0, role: "AXButton")]))
    #expect(count.roles["AXButton"] == .init(all: 1, named: 0))
    #expect(count.kinds == [:])
}

@Test func longNamesAreCountedNotShown() {
    let name = "Zanzibar, see you at the station tomorrow"
    let count = AppCount(Node(handle: 0, role: "AXWindow", children: [Node(handle: 0, role: "AXButton", title: name)]))
    #expect(count.longNames == ["button": 1])
    #expect(!count.description.contains("Zanzibar"))
}

