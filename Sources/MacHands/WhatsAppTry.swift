import FridayCore

extension AppHands {
    /// The name of the open chat, if it is the one with yourself.
    public func chatWithYourself() throws -> String? {
        try read().items.first { $0.kind == .title && $0.name == Permit.yourself }?.name
    }

    /// Types this name in WhatsApp's search and says how the results are built, without names or messages.
    public func describeSearch(for name: String) async -> String {
        do {
            guard let box = try read().items.first(where: { $0.kind == .field && $0.name == "Search" })?.id else { return "no search box" }
            defer { try? clearNow(box) }
            var typing = "ok"
            do { try typeNow(name, into: box) } catch { typing = "\(error)" }
            try await Task.sleep(for: .seconds(1.5))
            var left = 3000
            let node = trimmed(try window().node(&left), name)
            return "typing in search: \(typing)\nas Friday sees it: \(kinds(try read(), name))\n" + Discreet.outline(node) { handle, _ in
                "\((try? handle.value("AXFocused") as? Bool) == true ? "HAS THE CURSOR " : "")\(handle.aboutItsPlace())"
            }
        } catch { return "stopped: \(error)" }
    }

    private func kinds(_ screen: Screen, _ name: String) -> String {
        screen.items.map { "\($0.kind.rawValue)\(sameLetters($0.name, name) ? " SAME NAME" : "")\($0.value.map { " \($0.count) letters" } ?? "")" }.joined(separator: ", ")
    }

    /// Messages are left out altogether.
    private func trimmed(_ node: Node<Element>, _ name: String) -> Node<Element> {
        var node = node
        node.children = node.identifier == "ChatMessagesTableView" ? [] : node.children.map { trimmed($0, name) }
        if sameLetters(node.label, name) { node.label = "the open chat title" }
        return node
    }

    private func sameLetters(_ a: String, _ b: String) -> Bool { WhatsAppWindow.name(a) == WhatsAppWindow.name(b) }
}
