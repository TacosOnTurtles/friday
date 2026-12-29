import PretendApps
import Testing

@testable import FridayCore

private let locator = Locator(limit: .seconds(3), pause: .milliseconds(500))
private let maya = Target(.row, "Maya")
private let others: [PretendChat.Chat] = ["Ana", "Ben", "Cleo", "Dev", "Eli", "Fay", "Gus", "Hal"]

private func isInView(_ app: PretendChat) -> Bool {
    app.screen.items.filter { $0.kind == .row && $0.name == "Maya" }.count == 1
}

/// Hides the search box, so only scrolling is left.
private final class NoSearch: TargetApp {
    let inner: PretendChat
    init(_ inner: PretendChat) { self.inner = inner }
    var now: Duration { inner.now }
    func look() -> Screen { Screen(inner.screen.items.filter { $0.name != "Search" }) }
    func press(_ id: Int) throws { try inner.press(id) }
    func type(_ text: String, into id: Int) throws { try inner.type(text, into: id) }
    func clear(_ id: Int) throws { try inner.clear(id) }
    func open(_ name: String) throws { try inner.open(name) }
    func key(_ key: Step.Key) { inner.key(key) }
    func scroll(_ direction: ScrollDirection) { inner.scroll(direction) }
    func wait(_ time: Duration) { inner.wait(time) }
}

@Test(arguments: 0...8)
func aChatIsFoundWhereverItMovedTo(place: Int) async throws {
    var chats = others
    chats.insert("Maya", at: place)
    let app = PretendChat(chats, rows: 3)
    #expect(try await locator.bringIntoView(maya, in: app) == .inView)
    #expect(isInView(app))

    let noSearch = PretendChat(chats, rows: 3)
    #expect(try await locator.bringIntoView(maya, in: NoSearch(noSearch)) == .inView)
    #expect(isInView(noSearch))
}

@Test func aChatThatOnlySearchKnowsIsFound() async throws {
    let app = PretendChat(others + [PretendChat.Chat("Maya", onlyInSearch: true)], rows: 3)
    #expect(try await locator.bringIntoView(maya, in: app) == .inView)
}

@Test func slowSearchResultsAreWaitedFor() async throws {
    let app = PretendChat(others + ["Maya"], rows: 3)
    app.delay = .seconds(1)
    #expect(try await locator.bringIntoView(maya, in: app) == .inView)
    #expect(isInView(app))
}

@Test func aSecondMayaOffTheScreenIsNoticed() async throws {
    let chats = ["Maya"] + others + ["Maya"]
    #expect(try await locator.bringIntoView(maya, in: PretendChat(chats, rows: 3))
        == .stopped(#"2 things match row "Maya": row 1 and row 2, counting from the top"#))
    #expect(try await locator.bringIntoView(maya, in: NoSearch(PretendChat(chats, rows: 3)))
        == .stopped(#"2 things match row "Maya": row 1 and row 10, counting from the top"#))
}

@Test func aSecondMayaFarDownTheSearchResultsIsNoticed() async throws {
    let app = PretendChat(["Maya", "Maya A", "Maya B", "Maya C", "Maya"], rows: 2)
    guard case .stopped = try await locator.bringIntoView(maya, in: app) else {
        Issue.record("missed the second Maya")
        return
    }
}

@Test func itStopsAtTheEndIfTheChatIsNotThere() async throws {
    let app = PretendChat(others + ["Maya's mum"], rows: 3)
    #expect(try await locator.bringIntoView(maya, in: app)
        == .notThere(#"I don't see row "Maya", only "Maya's mum"; I looked through the whole list"#))
    #expect(app.screen.items[0].value == "")
}

@Test func wordsLeftInTheSearchBoxDoNotHideTheChat() async throws {
    let app = PretendChat(others + ["Maya"], rows: 3)
    try app.type("ana", into: try #require(app.screen.items[0].id))
    #expect(try await locator.bringIntoView(maya, in: app) == .inView)
    try await locator.clearSearch(in: app)
    #expect(app.screen.items[0].value == "")
}

@Test func aListThatNeverEndsStops() async throws {
    var short = locator
    short.mostWindows = 2
    #expect(try await short.bringIntoView(maya, in: NoSearch(PretendChat(others + ["Maya"], rows: 2)))
        == .stopped("the list is too long to check all of it"))
}
