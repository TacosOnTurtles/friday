import PretendApps
import Testing

@testable import FridayCore

/// These tests are about the runner, so the permit is wide and the whole-plan check is left out.
private let anyone = Permit(
    app: "Mail", people: ["Maya", "Tom", "Ana"], actions: [.press, .type, .risky(.send)])
private let runner = Runner(limit: .seconds(2), pause: .milliseconds(500))

private func run(
    _ text: String, in app: some TargetApp, agree: (Question) async -> Bool = { _ in false }
) async throws -> (result: RunResult, heard: [Int]) {
    var heard: [Int] = []
    let result = await runner.follow(try Plan(reading: text), permit: anyone, in: app, agree: agree) { line, _ in heard.append(line.number) }
    return (result, heard)
}

private func stop(_ result: RunResult) throws -> Stop {
    guard case .stopped(let stop) = result else {
        Issue.record("it didn't stop: \(result)")
        throw TrickyApp.Broken()
    }
    return stop
}

private let sendToMaya = """
    press row "Maya"
    see title "Maya"
    type field "Message" "Hi"
    see field "Message" = "Hi"
    press button "Send"
    see field "Message" = ""
    see text "Hi"
    done "Sent"
    """

@Test func aPlanRunsFromTopToBottom() async throws {
    let app = PretendChat(["Ana", "Maya"])
    let (result, heard) = try await run(sendToMaya, in: app, agree: { _ in true })
    #expect(result == .done("Sent"))
    #expect(heard == Array(1...8))
    #expect(app.sent == [PretendChat.Sent(to: "Maya", text: "Hi")])
}

@Test func noAnswerMeansNo() async throws {
    let app = PretendChat(["Ana", "Maya"])
    let why = try stop(try await run(sendToMaya, in: app).result)
    #expect(why.description == """
        Stopped at line 5, press button "Send"
        Why: you didn't say yes to: May I send? I would press button "Send" in "Maya". It says: "Hi"
        Already done: line 1, press row "Maya"; line 3, type field "Message" "Hi"
        """)
    #expect(app.sent == [])
}

@Test func aFailedCheckSaysTheStepBeforeItMayHaveHappened() async throws {
    let app = PretendChat(["Ana", "Maya"])
    app.opensInstead = "Ana"
    let why = try stop(try await run(sendToMaya, in: app).result)
    #expect(why.description == """
        Stopped at line 2, see title "Maya"
        Why: I don't see title "Maya"; I see "Ana"
        May have happened, not proven: line 1, press row "Maya"
        Nothing else was changed.
        """)
}

@Test func aStopBeforeAnythingSaysNothingWasChanged() async throws {
    let why = try stop(try await run(sendToMaya, in: PretendChat(["Ana"])).result)
    #expect(why.description.hasSuffix("Nothing was changed."))
}

@Test func aSecondFailedCheckStillCountsAsNotProven() async throws {
    let app = PretendChat(["Maya"])
    let plan = "press row \"Maya\"\nsee title \"Maya\"\nsee text \"Hello\"\ndone \"ok\""
    #expect(try stop(try await run(plan, in: app).result).unproven?.number == 1)
}

@Test func somethingThatIsOnlySometimesThereIsSkipped() async throws {
    let plan = "maybe press button \"Not now\"\ngone button \"Not now\"\ndone \"ok\""
    #expect(try await run(plan, in: PretendChat(["Maya"])).result == .done("ok"))
    let popup = TrickyApp([Item(.button, "Not now", id: 1), Item(.row, "Maya", id: 2)])
    popup.beforeLook = { if $0.pressed == [1] { $0.screen = Screen([Item(.row, "Maya", id: 2)]) } }
    #expect(try await run(plan, in: popup).result == .done("ok"))
    #expect(popup.pressed == [1])
}

@Test func returnIsNotPressedInAChatThePlanDidNotCheck() async throws {
    let app = TrickyApp([Item(.title, "Tom"), Item(.field, "Message", value: "Hi", id: 1)])
    let why = try stop(try await run("key \"Return\"\nsee field \"Message\" = \"\"\ndone \"ok\"", in: app).result)
    #expect(why.unproven == nil)
    #expect(app.keys == [])
}

/// Maya's chat was checked, then another was opened. Typing must wait for a new check.
@Test func openingAnotherChatForgetsTheOldCheck() async throws {
    let app = PretendChat(["Maya", "Tom"])
    let plan = """
        press row "Maya"
        see title "Maya"
        press row "Tom"
        see row "Tom"
        type field "Message" "Hi"
        see field "Message" = "Hi"
        done "ok"
        """
    #expect(try stop(try await run(plan, in: app).result).line.number == 5)
    #expect(app.screen.items.first { $0.name == "Message" }?.value == "")
}

@Test func anAppThatIsNotThereStops() async throws {
    let why = try stop(try await run("open \"Mail\"\nsee row \"Maya\"\ndone \"ok\"", in: PretendChat(["Maya"])).result)
    #expect(why.why.hasPrefix(#"opening "Mail" went wrong"#))
}

@Test func beingToldToStopIsReported() async throws {
    let app = TrickyApp([Item(.button, "Pin", id: 1)])
    app.beforePress = { _ in throw CancellationError() }
    let why = try stop(try await run("press button \"Pin\"\ngone button \"Pin\"\ndone \"ok\"", in: app).result)
    #expect(why.why == "it was told to stop")
    #expect(why.unproven?.number == 1)
}
