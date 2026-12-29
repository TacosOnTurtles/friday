import PretendApps
import Testing

@testable import FridayCore

private let presser = Presser(limit: .seconds(2), pause: .milliseconds(500))
private let maya = Target(.row, "Maya")

private func openTitles(_ app: PretendChat) -> [String] {
    app.screen.items.filter { $0.kind == .title }.map(\.name)
}

@Test func theOneMatchIsPressed() async throws {
    let app = PretendChat(["Ana", "Maya's mum", "Maya", "Mayank"])
    #expect(try await presser.press(maya, in: app) == .pressed)
    #expect(openTitles(app) == ["Maya"])
}

@Test func twoMatchesStopAndBothAreNamed() async throws {
    let app = PretendChat(["Maya", "Ana", "Maya"])
    #expect(try await presser.press(maya, in: app) == .stopped(
        #"2 things match row "Maya": row 1 and row 3, counting from the top"#, mayHaveHappened: false))
    #expect(openTitles(app) == [])
}

@Test func twoSpellingsOfOneNameStopToo() async throws {
    let app = PretendChat(["Maya", "maya"])
    guard case .stopped = try await presser.press(maya, in: app) else {
        Issue.record("it picked one")
        return
    }
    #expect(openTitles(app) == [])
}

@Test func aNearMatchIsNamedButNotPressed() async throws {
    let app = PretendChat(["Ana", "Maya's mum", "Mayank"])
    #expect(try await presser.press(maya, in: app)
        == .notThere(#"I don't see row "Maya", only "Maya's mum""#))
    #expect(openTitles(app) == [])
}

@Test func theKindMustMatchToo() async throws {
    let app = PretendChat([PretendChat.Chat("Tom", messages: ["Send"])])
    #expect(try await presser.press(Target(.button, "Send"), in: app) == .notThere(#"I don't see button "Send""#))
}
