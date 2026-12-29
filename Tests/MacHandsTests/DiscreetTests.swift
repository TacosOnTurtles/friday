import FridayCore
import Testing

@testable import MacHands

@Test func aPrivateWindowIsDescribedWithoutItsWords() {
    var chat = Node(handle: 0, role: "AXButton", label: "Maya, see you at 6, 10:32")
    chat.identifier = "chat_list_cell_maya"
    var box = Node(handle: 0, role: "AXTextArea", label: "Compose message", value: "Secret draft")
    box.identifier = "composerTextView"
    let window = Node(handle: 0, role: "AXWindow", title: "\u{200E}WhatsApp", children: [
        chat, box, Node(handle: 0, role: "AXHeading", label: "Maya"), Node(handle: 0, role: "Maya"),
        Node(handle: 0, role: "AXStaticText", value: "Call Maya"), Node(handle: 0, role: "AXButton", title: "Send"),
    ])
    let shown = Discreet.outline(window)
    for secret in ["maya", "secret", "see", "10:32"] { #expect(!shown.lowercased().contains(secret), "\(secret)") }
    for part in ["title=\"WhatsApp\"", "\"Compose message\"", "\"composerTextView\"", "\"Send\"", "(25 letters, 7 words, 2 commas)"] { #expect(shown.contains(part), "\(part)") }
}

@Test func aBoxThatGivesNoAnswerIsNotEmpty() {
    let box = Node(handle: 0, role: "AXTextArea", title: "Message")
    #expect(WindowReader.read(box).map(\.item) == [Item(.field, "Message", value: nil)])
}
