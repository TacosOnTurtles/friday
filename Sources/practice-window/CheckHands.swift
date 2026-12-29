import AppKit
import FridayCore
import MacHands

// The practice window uses Friday's real hands on itself. It needs no permission,
// because it touches nothing but its own window, which stays invisible.

/// A window that isn't in front gets no keys, so this passes them on.
private final class CheckApp: NSApplication {
    var chat: ChatWindow?

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown || event.type == .keyUp { chat?.window.sendEvent(event) } else { super.sendEvent(event) }
    }
}

/// A program may only read its own window from its main thread.
private struct OnMain: TargetApp, @unchecked Sendable {
    let hands: AppHands

    func look() async throws -> Screen { try await MainActor.run { try hands.read() } }
    func open(_ name: String) async throws {}
    func press(_ id: Int) async throws { try await MainActor.run { try hands.pressNow(id) } }
    func type(_ text: String, into id: Int) async throws { try await MainActor.run { try hands.typeNow(text, into: id) } }
    func clear(_ id: Int) async throws { try await MainActor.run { try hands.clearNow(id) } }
    func key(_ key: Step.Key) async throws { try await MainActor.run { try hands.keyNow(key) } }
    func scroll(_ direction: ScrollDirection) async throws { try await MainActor.run { try hands.scrollNow(direction) } }
    var now: Duration { hands.now }
    func wait(_ time: Duration) async throws { try await Task.sleep(for: time) }
}

@MainActor
func checkHands(plans: String) -> Never {
    let app = CheckApp.shared as! CheckApp
    app.setActivationPolicy(.accessory)
    let chat = ChatWindow()
    app.chat = chat
    chat.window.alphaValue = 0
    chat.window.orderBack(nil)
    Task.detached {
        let ok = await tryHands(on: chat, plans: plans)
        exit(ok ? 0 : 1)
    }
    app.run()
    exit(1)
}

private nonisolated func tryHands(on chat: ChatWindow, plans: String) async -> Bool {
    let hands = OnMain(hands: .forThisProcess())
    var wrong = false
    func check(_ ok: Bool, _ what: String) {
        print(ok ? "✓ \(what)" : "✗ \(what)")
        if !ok { wrong = true }
    }
    do {
        // A new window puts the cursor in its search box a moment after it opens.
        try await hands.wait(.milliseconds(500))
        let first = try await hands.look()
        print(first, "\n")
        check(first.items.contains { $0.kind == .field && $0.name == "Search" && $0.value == "" }, "it reads the search box")
        check(try await hands.look() == first, "two looks give the same list and ids")

        let send = try Plan(reading: String(contentsOfFile: plans + "/send-maya.txt", encoding: .utf8))
        let permit = Permit(app: "Chat", people: ["Maya"], actions: [.press, .type, .risky(.send)])
        var asked = ""
        let result = await Runner().run(send, permit: permit, in: hands, agree: { asked = $0.description; return true }) { line, proof in
            print("    \(line.number). \(line.step): \(proof)")
        }
        print("    \(result)")
        check(result == .done("Sent to Maya."), "it messages Maya, who starts off the screen")
        check(asked.contains("in \"Maya\"") && asked.contains("See you at 6"), "it asks first")
        check(await chat.sent == [.init(to: "Maya", text: "See you at 6")], "exactly one message, to Maya")

        // The task Friday exists for: others push Maya off the screen, then she is messaged again without AI.
        var tasks = SavedTasks()
        check(tasks.learn("tell Maya See you at 6", plan: send, app: "Chat") != nil, "it saves the task that worked")
        func onScreen() async throws -> [String] { try await hands.look().items.filter { $0.kind == .row }.map(\.name) }
        func again(_ name: String) async throws -> Bool {
            guard let found = try await tasks.find("tell \(name) hello", app: "Chat", in: hands) else { return false }
            return await Runner().run(found.plan, permit: found.permit, in: hands, agree: { _ in true }) == .done("Sent to \(name).")
        }
        check(try await onScreen().contains("Maya"), "Maya's chat is at the top after her message")
        var others = 0
        for name in ["Mia", "Leo", "Kim", "Jon", "Ida", "Hal", "Gus", "Fay", "Eli", "Dev", "Cleo", "Ben", "Ana", "Tom", "Sue", "Ravi"] where try await onScreen().contains("Maya") {
            guard try await again(name) else { check(false, "the repeat for \(name) didn't work"); break }
            others += 1
        }
        check(try await !onScreen().contains("Maya"), "\(others) other chats pushed Maya off the screen")
        check(try await again("Maya"), "the repeat finds her with no AI")
        let sent = await chat.sent
        check(sent.last == .init(to: "Maya", text: "hello") && sent.count == others + 2, "one message each, the last to Maya")

        let alex = try Plan(reading: "open \"Chat\"\nsee field \"Search\"\npress row \"Alex\"\nsee title \"Alex\"\ndone \"ok\"")
        let two = await Runner().run(alex, permit: Permit(app: "Chat", people: ["Alex"], actions: [.press]), in: hands)
        if case .stopped(let stop) = two { check(stop.why.hasPrefix("2 things match"), "it stops at two people called Alex: \(stop.why)") } else { check(false, "it should stop at two people called Alex") }

        var names: Set<String> = []
        for direction in [ScrollDirection.up, .down] {
            for _ in 0..<20 {
                names.formUnion(try await hands.look().items.filter { $0.kind == .row }.map(\.name))
                try await hands.scroll(direction)
            }
        }
        let all = await chat.names
        check(names == all, "scrolling shows every one of the \(all.count) names; missed: \(all.subtracting(names).sorted())")

        let odd = "Zoë 👩‍👩‍👧 “ok” नमस्ते, a longer line to type"
        let screen = try await hands.look()
        guard let box = screen.items.first(where: { $0.name == "Message" })?.id else { throw NothingDone("no message box") }
        try await hands.type(odd, into: box)
        try await hands.wait(.milliseconds(200))
        check(try await hands.look().items.contains { $0.name == "Message" && $0.value == odd }, "accents, emoji and other scripts arrive whole")
    } catch {
        check(false, "\(error)")
    }
    return !wrong
}
