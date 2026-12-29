import Foundation
import PretendApps
import Testing

@testable import FridayCore

private func runMayaTask(
    _ scene: Scene = .onscreen, in app: PretendChat, agree: (Question) async -> Bool = { _ in false }
) async throws -> RunResult {
    let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "plans/\(scene.plan).txt")
    let plan = try Plan(reading: String(contentsOf: file, encoding: .utf8))
    return await Runner().run(plan, permit: scene.permit, in: app, agree: agree)
}

private let message = PretendChat.Sent(to: "Maya", text: "See you at 6")

@Test(arguments: Scene.allCases.filter { $0.shouldWork && $0.plan == "message-maya" })
func theTaskWorks(scene: Scene) async throws {
    let app = try scene.makeApp()
    let result = try await runMayaTask(in: app)
    #expect(result == .done("Your message to Maya is typed. It isn't sent."))
    #expect(app.drafts == [message])
    #expect(app.sent == [])
    #expect(app.screen.items[0].value == "", "it should leave the search box empty")
}

@Test(arguments: [
    (Scene.two, 3, #"2 things match row "Maya": row 1 and row 2, counting from the top"#),
    (.missing, 3, #"I don't see row "Maya", only "Maya's mum"; I looked through the whole list"#),
    (.dead, 4, #"I don't see title "Maya", or any other title"#),
    (.wrong, 4, #"I don't see title "Maya"; I see "Tom""#),
    (.draft, 5, #"field "Message" already says "Sorry about""#),
])
func theTaskStopsAndSaysWhy(scene: Scene, line: Int, why: String) async throws {
    let app = try scene.makeApp()
    let before = app.drafts
    guard case .stopped(let stop) = try await runMayaTask(in: app) else {
        Issue.record("it went on in a bad situation")
        return
    }
    #expect(stop.line.number == line)
    #expect(stop.why == why)
    #expect(app.drafts == before, "nothing may be typed anywhere")
    #expect(app.sent == [])
}

@Test func everyBadSceneIsTested() {
    #expect(Scene.allCases.filter { !$0.shouldWork } == [.two, .missing, .dead, .wrong, .draft, .deadsend, .stray])
}

/// The case this project started with: the same task again, after the list has changed.
@Test func theSamePlanWorksAgainAfterTheChatHasMoved() async throws {
    let first = try Scene.onscreen.makeApp()
    #expect(try await runMayaTask(in: first) == .done("Your message to Maya is typed. It isn't sent."))
    let later = try Scene.faraway.makeApp()
    #expect(try await runMayaTask(in: later) == .done("Your message to Maya is typed. It isn't sent."))
}

@Test func sendingAsksFirst() async throws {
    let yes = try Scene.send.makeApp()
    #expect(try await runMayaTask(.send, in: yes, agree: { _ in true }) == .done("Sent to Maya."))
    #expect(yes.sent == [message])

    let no = try Scene.send.makeApp()
    guard case .stopped = try await runMayaTask(.send, in: no) else {
        Issue.record("it went on without a yes")
        return
    }
    #expect(no.sent == [])
}

@Test func aDeadSendButtonIsNotCalledSent() async throws {
    let app = try Scene.deadsend.makeApp()
    guard case .stopped(let stop) = try await runMayaTask(.deadsend, in: app, agree: { _ in true }) else {
        Issue.record("it said sent")
        return
    }
    #expect(stop.unprovenRisk == .send)
    #expect(app.sent == [])
}

@Test func aPlanForSomeoneElseNeverStarts() async throws {
    guard case .refused = try await runMayaTask(.stray, in: Scene.stray.makeApp(), agree: { _ in true }) else {
        Issue.record("it started")
        return
    }
}
