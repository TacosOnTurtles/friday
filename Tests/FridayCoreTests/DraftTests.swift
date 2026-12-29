import PretendApps
import Testing

@testable import FridayCore

private let draft = """
    open "WhatsApp"
    see field "Search"
    press row "Maya"
    see title "Maya"
    see field "Message" = ""
    type field "Message" "I'll be late"
    see field "Message" = "I'll be late"
    done "Typed it."
    """

private func whatsApp() -> PretendChat {
    let app = PretendChat(["Tom", "Maya", "Maya's mum"])
    app.appName = "WhatsApp"
    return app
}

private func run(_ app: PretendChat, _ text: String, said: String = "tell Maya on WhatsApp I'll be late") async throws -> RunResult {
    let plan = try Plan(reading: text)
    return await Runner().run(plan, permit: Permit(yourWords: said, plan: plan, app: "WhatsApp"), in: app, agree: { _ in true })
}

@Test func aDraftIsTypedAndNotSent() async throws {
    let app = whatsApp()
    #expect(try await run(app, draft) == .done("Typed it."))
    #expect(app.sent.isEmpty && app.drafts == [.init(to: "Maya", text: "I'll be late")])
}

@Test func inWhatsAppNothingCanBeSentEvenIfYouSayYes() async throws {
    // The Send button is there, the words ask for sending, and every question is answered yes.
    for way in ["press button \"Send\"", "key \"Return\""] {
        let app = whatsApp()
        let result = try await run(app, draft.replacing("done", with: "\(way)\nsee field \"Message\" = \"\"\ndone"), said: "send Maya I'll be late on WhatsApp now")
        guard case .refused = result else { Issue.record("it started: \(result)"); return }
        #expect(app.sent.isEmpty && app.drafts.isEmpty)
    }
}

@Test func somethingYouHadStartedIsLeftAlone() async throws {
    let app = whatsApp()
    let maya = try #require(app.screen.items.first { $0.name == "Maya" }?.id)
    try app.press(maya)
    let box = try #require(app.screen.items.first { $0.name == "Message" }?.id)
    try app.type("dear", into: box)
    guard case .stopped = try await run(app, draft) else { Issue.record("it went on"); return }
    #expect(app.drafts == [.init(to: "Maya", text: "dear")])
}

@Test func whatsAppIsUsedOnlyWhenYouSayIt() {
    for said in ["tell Maya on WhatsApp hi", "whatsapp Maya", "Whats app Tom hello", "whatsapp Maya 5 plus 5 is 10"] { #expect(AppGuide.meant(by: said).app == "WhatsApp", "\(said)") }
    #expect(AppGuide.meant(by: "make a note to whatsapp Maya").app == "Notes")
    #expect(AppGuide.meant(by: "tell Maya hi").app == "Chat")
}

@Test func aSearchBoxThatGivesNoAnswerIsNotUsed() async throws {
    // Without the search box it looks through the list instead.
    let app = Unreadable(whatsApp())
    #expect(try await Locator().bringIntoView(Target(.row, "Tom"), in: app) == .inView)
    #expect(!app.typed)
}

/// Its search box never says what is in it.
private final class Unreadable: TargetApp {
    let app: PretendChat
    var typed = false
    init(_ app: PretendChat) { self.app = app }

    func look() -> Screen {
        Screen(app.screen.items.map { item in
            var item = item
            if item.name == "Search" { item.value = nil }
            return item
        })
    }
    func open(_ name: String) throws { try app.open(name) }
    func press(_ id: Int) throws { try app.press(id) }
    func type(_ text: String, into id: Int) throws { typed = true }
    func clear(_ id: Int) throws { typed = true }
    func key(_ key: Step.Key) {}
    func scroll(_ direction: ScrollDirection) { app.scroll(direction) }
    var now: Duration { app.now }
    func wait(_ time: Duration) { app.wait(time) }
}
