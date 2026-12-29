import FridayCore
import PretendApps
import Testing

private let people: [PretendChat.Chat] = ["Ana", "Ben", "Cleo", "Dev", "Eli", "Fay", "Gus", "Maya"]

extension PretendChat {
    /// The names in the part of the chat list that shows.
    var rowNames: [String] { screen.items.filter { $0.kind == .row }.map(\.name) }

    func ids(_ kind: Item.Kind, _ name: String) -> [Int] {
        screen.items.filter { $0.kind == kind && $0.name == name }.compactMap(\.id)
    }

    /// The one thing with this name. Fails the test if there are none or two.
    func only(_ kind: Item.Kind, _ name: String) throws -> Int {
        let found = ids(kind, name)
        try #require(found.count == 1, "\(found.count) of \(kind) \(name) on:\n\(screen)")
        return found[0]
    }
}

@Test func onlySomeChatsFit() {
    let app = PretendChat(people, rows: 3)
    #expect(app.screen.description == """
        field "Search" = ""
        row "Ana"
        row "Ben"
        row "Cleo"
        """)
}

@Test func scrollingShowsTheRestAndStopsAtTheEnds() {
    let app = PretendChat(people, rows: 3)
    app.scroll(.down)
    #expect(app.rowNames == ["Dev", "Eli", "Fay"])
    app.scroll(.down)
    #expect(app.rowNames == ["Fay", "Gus", "Maya"])
    app.scroll(.down)
    #expect(app.rowNames == ["Fay", "Gus", "Maya"])
    for _ in 1...5 { app.scroll(.up) }
    #expect(app.rowNames == ["Ana", "Ben", "Cleo"])
}

@Test func aShortListDoesNotScroll() {
    let app = PretendChat(["Ana", "Ben"], rows: 3)
    app.scroll(.down)
    #expect(app.rowNames == ["Ana", "Ben"])
}

@Test func searchingFindsAChatThatIsOffTheScreen() throws {
    let app = PretendChat(people, rows: 3)
    app.scroll(.down)
    let search = try app.only(.field, "Search")
    try app.type("may", into: search)
    #expect(app.rowNames == ["Maya"])
    try app.type("x", into: search)
    #expect(app.rowNames == [])
    try app.clear(search)
    #expect(app.rowNames == ["Ana", "Ben", "Cleo"])
}

@Test func pressingARowOpensThatChat() throws {
    let app = PretendChat(["Ana", PretendChat.Chat("Tom", messages: ["Maya"])])
    #expect(!app.screen.items.contains { $0.kind == .title })
    try app.press(app.only(.row, "Tom"))
    #expect(app.screen.description == """
        field "Search" = ""
        row "Ana"
        row "Tom"
        title "Tom"
        text "Maya"
        field "Message" = ""
        button "Send"
        """)
}

@Test func twoChatsWithOneNameOpenSeparately() throws {
    let app = PretendChat([PretendChat.Chat("Maya", messages: ["from work"]), PretendChat.Chat("Maya", messages: ["from school"])])
    let mayas = app.ids(.row, "Maya")
    try #require(mayas.count == 2)
    try app.press(mayas[1])
    #expect(app.screen.items.contains(Item(.text, "from school")))
    #expect(!app.screen.items.contains(Item(.text, "from work")))
}

@Test func whatIsOffTheScreenCannotBePressed() throws {
    let app = PretendChat(people, rows: 3)
    let ana = try app.only(.row, "Ana")
    app.scroll(.down)
    #expect(throws: PretendChat.Refusal.notOnScreen) { try app.press(ana) }
    #expect(!app.screen.items.contains { $0.kind == .title })
}

@Test func typingStaysInTheOpenChatAndSendsNothing() throws {
    let app = PretendChat(["Ana", "Tom"])
    try app.press(app.only(.row, "Tom"))
    let box = try app.only(.field, "Message")
    try app.type("See you ", into: box)
    try app.type("at 6", into: box)
    #expect(app.screen.items.first { $0.name == "Message" }?.value == "See you at 6")

    try app.press(app.only(.row, "Ana"))
    #expect(app.screen.items.first { $0.name == "Message" }?.value == "")
    try app.press(app.only(.row, "Tom"))
    #expect(app.screen.items.first { $0.name == "Message" }?.value == "See you at 6")
    #expect(app.sent == [])
}

@Test func sendingIsRecordedAndMovesTheChatToTheTop() throws {
    let app = PretendChat(["Ana", "Ben", "Tom"])
    try app.press(app.only(.row, "Tom"))
    try app.type("Hi", into: app.only(.field, "Message"))
    try app.press(app.only(.button, "Send"))
    #expect(app.sent == [PretendChat.Sent(to: "Tom", text: "Hi")])
    #expect(app.rowNames == ["Tom", "Ana", "Ben"])
    #expect(app.screen.items.first { $0.name == "Message" }?.value == "")
    #expect(app.screen.items.contains(Item(.text, "Hi")))
}

@Test func anEmptyMessageIsNotSent() throws {
    let app = PretendChat(["Tom"])
    try app.press(app.only(.row, "Tom"))
    try app.press(app.only(.button, "Send"))
    #expect(app.sent == [])
}

@Test func aButtonIsNotAFieldToTypeIn() throws {
    let app = PretendChat(["Tom"])
    try app.press(app.only(.row, "Tom"))
    let send = try app.only(.button, "Send")
    #expect(throws: PretendChat.Refusal.notAField) { try app.type("Hi", into: send) }
}

// MARK: Misbehaving

@Test func aSlowAppShowsTheOldChatUntilTimePasses() throws {
    let app = PretendChat(["Ana", "Tom"])
    try app.press(app.only(.row, "Ana"))
    app.delay = .seconds(2)
    try app.press(app.only(.row, "Tom"))
    #expect(app.ids(.title, "Tom").isEmpty)
    #expect(app.screen.items.contains(Item(.title, "Ana")))
    app.wait(.seconds(1))
    #expect(app.screen.items.contains(Item(.title, "Ana")))
    app.wait(.seconds(1))
    #expect(app.screen.items.contains(Item(.title, "Tom")))
}

@Test func slowSearchResultsComeAfterTheWordsInTheBox() throws {
    let app = PretendChat(people, rows: 3)
    app.delay = .seconds(1)
    try app.type("maya", into: app.only(.field, "Search"))
    #expect(app.screen.items[0].value == "maya")
    #expect(app.rowNames == ["Ana", "Ben", "Cleo"])
    app.wait(.seconds(1))
    #expect(app.rowNames == ["Maya"])
}

@Test func anIgnoredPressDoesNothingAndSaysNothing() throws {
    let app = PretendChat(["Ana", "Tom"])
    app.ignoredPresses = 1
    let before = app.screen
    try app.press(app.only(.row, "Tom"))
    #expect(app.screen == before)
    try app.press(app.only(.row, "Tom"))
    #expect(app.screen.items.contains(Item(.title, "Tom")))
}

@Test func aDeadSendButtonNeverSends() throws {
    let app = PretendChat(["Tom"])
    try app.press(app.only(.row, "Tom"))
    try app.type("Hi", into: app.only(.field, "Message"))
    app.ignoredPresses = .max
    for _ in 1...3 { try app.press(app.only(.button, "Send")) }
    app.wait(.seconds(60))
    #expect(app.sent == [])
    #expect(app.screen.items.first { $0.name == "Message" }?.value == "Hi")
}

@Test func thePracticeWindowHasTheHardCases() {
    let names = PretendChat.forPracticeWindow().rowNames
    #expect(names.count > 50)
    #expect(names.filter { $0 == "Alex" }.count == 2)
    #expect(names.filter { $0 == "Maya" }.count == 1)
    #expect((names.firstIndex(of: "Maya") ?? 0) > 30, "Maya should start off the screen")
}
