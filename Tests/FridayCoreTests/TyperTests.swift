import PretendApps
import Testing

@testable import FridayCore

private let typer = Typer(limit: .seconds(2), pause: .milliseconds(500))

private func chat(_ title: String, message: String? = "") -> [Item] {
    [Item(.title, title), Item(.field, "Message", value: message, id: 1)]
}

private func type(_ text: String = "Hi", place: String? = "Maya", in app: TrickyApp) async throws -> Typer.Outcome {
    try await typer.type(text, field: "Message", place: place, in: app)
}

@Test func itTypesAndProvesTheWordsAreThere() async throws {
    let app = PretendChat(["Maya"])
    try app.press(try #require(app.screen.items[1].id))
    #expect(try await typer.type("See you at 6", field: "Message", place: "Maya", in: app) == .typed)
    #expect(app.screen.items.first { $0.name == "Message" }?.value == "See you at 6")
    #expect(app.sent == [])
}

@Test func itRefusesInTheWrongChat() async throws {
    let app = TrickyApp(chat("Tom"))
    #expect(try await type(in: app) == .stopped(#""Tom" is open, not "Maya""#, mayHaveHappened: false))
    #expect(app.typed == [])
}

@Test func itRefusesWhenThePlanNeverCheckedTheChat() async throws {
    let app = TrickyApp(chat("Tom"))
    guard case .stopped(let why, false) = try await type(place: nil, in: app) else {
        Issue.record("typed without knowing which chat is open")
        return
    }
    #expect(why.hasPrefix(#""Tom" is open, and the plan didn't check"#))
    #expect(app.typed == [])
}

@Test func itLeavesSomethingYouStartedAlone() async throws {
    let app = TrickyApp(chat("Maya", message: "Dear"))
    #expect(try await type(in: app) == .stopped(#"field "Message" already says "Dear""#, mayHaveHappened: false))
    #expect(app.typed == [])
}

@Test func itRefusesABoxItCannotRead() async throws {
    let app = TrickyApp(chat("Maya", message: nil))
    guard case .stopped(_, mayHaveHappened: false) = try await type(in: app) else {
        Issue.record("typed in a box it can't read")
        return
    }
    #expect(app.typed == [])
}

@Test func twoBoxesWithOneNameStop() async throws {
    let app = TrickyApp(chat("Maya") + [Item(.field, "Message", value: "", id: 2)])
    #expect(try await type(in: app) == .stopped(
        #"2 things match field "Message": field 1 and field 2, counting from the top"#, mayHaveHappened: false))
}

@Test func aChatThatChangesDuringTypingIsCaught() async throws {
    let app = TrickyApp(chat("Maya"))
    app.beforeTyping = { $0.screen = Screen(chat("Tom")) }
    #expect(try await type(in: app) == .stopped(#""Tom" is open, not "Maya""#, mayHaveHappened: true))
}

@Test func wordsThatTheAppChangesAreCaught() async throws {
    let app = TrickyApp(chat("Maya"))
    app.beforeLook = { if !$0.typed.isEmpty { $0.screen = Screen(chat("Maya", message: "Ho")) } }
    #expect(try await type(in: app) == .stopped(#"field "Message" says "Ho", not "Hi""#, mayHaveHappened: true))
    #expect(app.typed == ["Hi"])
}

@Test func typingThatGoesWrongIsNotTriedAgain() async throws {
    let app = TrickyApp(chat("Maya"))
    var tries = 0
    app.beforeTyping = { _ in
        tries += 1
        throw TrickyApp.Broken()
    }
    #expect(try await type(in: app)
        == .stopped(#"typing in field "Message" went wrong: Broken()"#, mayHaveHappened: true))
    #expect(tries == 1)
}
