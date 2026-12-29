import PretendApps
import Testing

@testable import FridayCore

private let note = """
    open "Notes"
    see button "New Note"
    press button "New Note"
    see field "Note" = ""
    type field "Note" "buy teh milk"
    see field "Note" = "buy teh milk"
    done "Made a new note."
    """

private func run(_ app: PretendNotes, _ plan: String = note) async throws -> RunResult {
    let plan = try Plan(reading: plan)
    return await Runner().run(plan, permit: Permit(yourWords: "make a note: buy teh milk", plan: plan, app: "Notes"), in: app)
}

@Test func aNewNoteIsWrittenAndTheOldOneIsNotTouched() async throws {
    let app = PretendNotes()
    #expect(try await run(app) == .done("Made a new note."))
    #expect(app.notes == ["My old note", "buy teh milk"])
}

@Test func withoutANewNoteNothingIsTyped() async throws {
    let app = PretendNotes()
    app.newIsDead = true
    guard case .stopped = try await run(app) else { Issue.record("it went on"); return }
    // Even a plan that skips the new note can't write in an old one.
    guard case .stopped = try await run(app, note.replacing("press button \"New Note\"\nsee field \"Note\" = \"\"\n", with: "")) else { Issue.record("it typed"); return }
    #expect(app.notes == ["My old note"])
}

@Test func aCorrectedWordIsNoticed() async throws {
    let app = PretendNotes()
    app.corrects = ("teh", "the")
    guard case .stopped(let stop) = try await run(app) else { Issue.record("it said the note was right"); return }
    #expect(stop.why.contains("buy the milk"))
}
