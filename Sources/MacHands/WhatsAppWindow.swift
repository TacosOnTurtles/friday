/// Shows Friday only what a draft needs, and hides the rest, such as messages, calls and Send.
enum WhatsAppWindow {
    /// How the real window is built isn't known yet, so nothing in it is shown.
    static func onlyWhatIsNeeded<Handle>(_ window: Node<Handle>) -> Node<Handle> {
        Node(handle: window.handle, role: "AXGroup")
    }
}
