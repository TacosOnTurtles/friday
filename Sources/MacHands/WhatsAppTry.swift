import ApplicationServices
import Carbon.HIToolbox
import FridayCore

extension AppHands {
    /// Finds out how WhatsApp's search and message box answer. What it returns holds no names or messages.
    ///
    /// It searches for the chat that is open, and types a few letters in it only if that is the chat
    /// with yourself and the box is empty. It takes them out again. Nothing here can send.
    public func tryWhatsApp() async -> String {
        var said: [String] = []
        func pause(_ ms: Int) async throws {
            try await Task.sleep(for: .milliseconds(ms))
            try stopped()
        }
        func whole() throws -> Node<Element> {
            var left = 3000
            return try window().node(&left)
        }
        func all(_ node: Node<Element>) -> [Node<Element>] { [node] + node.children.flatMap(all) }
        do {
            try await open("WhatsApp")
            try await pause(500)
            let first = all(try whole())
            guard let label = first.first(where: { $0.identifier == WhatsAppWindow.title })?.label else { return "no chat is open" }
            let name = WhatsAppWindow.plain(label)
            let mine = name.hasSuffix("(You)")
            said.append("title ends: \(Discreet.endings(name)); it is the chat with yourself: \(mine)")
            said.append("as Friday sees it: \(kinds(try read(), name))")
            let list = first.first { $0.identifier == WhatsAppWindow.list }?.children ?? []
            said.append("list labels after the name: " + list.map { "[\(Discreet.endings(WhatsAppWindow.plain($0.label)))]" }.joined(separator: " "))

            if let box = first.first(where: { $0.identifier == WhatsAppWindow.box })?.handle {
                said.append("BOX, untouched\n\(box.aboutItsAnswers())")
                if mine, first.contains(where: { $0.identifier == WhatsAppWindow.voice }), try box.words() ?? "" == "" {
                    said.append("setting the focus: \(outcome { try box.set("AXFocused", kCFBooleanTrue) })")
                    try await pause(300)
                    if try box.value("AXFocused") as? Bool != true { said.append("pressing it instead: \(outcome { try box.press() })"); try await pause(300) }
                    said.append("BOX, with the cursor\n\(box.aboutItsAnswers())")
                    try mayType(in: box)
                    try send(key: 0, words: "Friday test")
                    try await pause(500)
                    said.append("BOX, after typing 11 letters; it reads back the same: \(try box.words() == "Friday test")\n\(box.aboutItsAnswers())")
                    said.append("bar now: " + all(try whole()).map(\.identifier).filter { $0.hasPrefix("ChatBar_") }.joined(separator: ", "))
                    // Out again, one letter at a time.
                    for _ in 0..<11 { try mayType(in: box); try send(key: CGKeyCode(kVK_Delete)) }
                    try await pause(400)
                    said.append("BOX, emptied again\n\(box.aboutItsAnswers())")
                    said.append("bar now: " + all(try whole()).map(\.identifier).filter { $0.hasPrefix("ChatBar_") }.joined(separator: ", "))
                }
            }

            guard let search = first.first(where: WhatsAppWindow.isSearch)?.handle else { return said.joined(separator: "\n\n") }
            said.append("pressing Search: \(outcome { try search.press() })")
            try await pause(800)
            said.append("WITH SEARCH OPEN\n\(try outline(whole(), name))")
            let boxes = all(try whole()).filter { ["AXTextField", "AXTextArea", "AXSearchField"].contains($0.role) && $0.identifier != WhatsAppWindow.box }
            guard boxes.count == 1 else { said.append("boxes to search in: \(boxes.count)"); return said.joined(separator: "\n\n") }
            let field = boxes[0].handle
            if try field.value("AXFocused") as? Bool != true { try? field.set("AXFocused", kCFBooleanTrue); try await pause(300) }
            try mayType(in: field)
            for part in Self.parts(of: String(name.prefix { $0 != "(" }).trimmingCharacters(in: .whitespaces)) { try mayType(in: field); try send(key: 0, words: part) }
            try await pause(1500)
            said.append("WITH A NAME IN SEARCH\n\(try outline(whole(), name))\n\(field.aboutItsAnswers())")
            // Esc closes the search. It can't send anything.
            try mayType(in: field)
            try send(key: CGKeyCode(kVK_Escape))
            try await pause(800)
            said.append("AFTER ESC\n\(try outline(whole(), name))")
        } catch { said.append("stopped: \(error)") }
        return said.joined(separator: "\n\n")
    }

    private func stopped() throws { _ = try read() }

    private func outcome(_ act: () throws -> Void) -> String {
        do { try act(); return "ok" } catch { return "\(error)" }
    }

    private func kinds(_ screen: Screen, _ name: String) -> String {
        screen.items.map { "\($0.kind.rawValue)\(sameLetters($0.name, name) ? " SAME AS TITLE" : "")\($0.value.map { " \($0.count) letters" } ?? "")" }.joined(separator: ", ")
    }

    /// The list side of the window only. Messages are left out altogether.
    private func outline(_ node: Node<Element>, _ name: String) -> String {
        func trimmed(_ node: Node<Element>) -> Node<Element> {
            var node = node
            if node.identifier == "ChatMessagesTableView" { node.children = [] } else { node.children = node.children.map(trimmed) }
            if sameLetters(node.label, name) { node.label = "the open chat title" }
            return node
        }
        return Discreet.outline(trimmed(node)) { handle, _ in handle.aboutItsPlace() }
    }

    private func sameLetters(_ a: String, _ b: String) -> Bool { WhatsAppWindow.name(a) == WhatsAppWindow.name(b) }
}
