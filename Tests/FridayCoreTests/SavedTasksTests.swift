import Foundation
import PretendApps
import Testing

@testable import FridayCore

private func sending(_ text: String, to name: String, box: String = "Message", button: String = "Send") throws -> Plan {
    try Plan(reading: """
        open "Chat"
        see field "Search"
        press row "\(name)"
        see title "\(name)"
        type field "\(box)" "\(text)"
        see field "\(box)" = "\(text)"
        press button "\(button)"
        see field "\(box)" = ""
        see text "\(text)"
        done "Told \(name)"
        """)
}

private func remembered() throws -> SavedTasks {
    var tasks = SavedTasks()
    _ = try #require(tasks.learn("tell Maya I'll be late", plan: try sending("I'll be late", to: "Maya"), app: "Chat"))
    return tasks
}

private func run(_ found: SavedTasks.Repeat, in app: PretendChat, agree: Bool = true) async -> RunResult {
    await Runner().run(found.plan, permit: found.permit, in: app) { _ in agree }
}

/// The task Friday exists for.
@Test func aRepeatWorksAfterTheChatMovedOffTheScreen() async throws {
    let tasks = try remembered()
    let app = PretendChat.forPracticeWindow(rows: 8)
    let requests = [("Maya", "I'll be late"), ("Tom", "I'm outside"), ("Ana", "see you"), ("Maya's mum", "dinner was great"), ("Book club", "I'm in"), ("Zoe", "hi"), ("Dev", "ok"), ("Kim", "yes"), ("Leo", "no"), ("Gus", "done"), ("Maya", "nearly there")]
    for (name, text) in requests {
        if name == "Maya" { #expect(!app.screen.items.contains { $0.name == "Maya" }, "Maya should be off the screen") }
        let found = try #require(try await tasks.find("tell \(name) \(text)", app: "Chat", in: app), "\(name)")
        #expect(await run(found, in: app) == .done("Sent to \(name)."))
    }
    #expect(app.sent == requests.map { .init(to: $0.0 == "Zoe" ? "Zoë" : $0.0, text: $0.1) })
}

@Test func aRepeatStillAsksBeforeItSends() async throws {
    let app = PretendChat.forPracticeWindow(rows: 8)
    let found = try #require(try await remembered().find("tell Tom hi there", app: "Chat", in: app))
    guard case .stopped = await run(found, in: app, agree: false) else { Issue.record("it should stop"); return }
    #expect(app.sent.isEmpty)
}

@Test(arguments: ["tell Nobody hello", "tell Alex Smith hello", "ask Tom are you in", "tell Tom that I'm in", "tell Tom", "book a table"])
func whenItIsNotSureItAsksTheAI(words: String) async throws {
    let app = PretendChat(["Ana", "Alex", "Alex Smith (work)", "Tom", "Ben", "Cleo", "Dev"], rows: 3)
    #expect(try await remembered().find(words, app: "Chat", in: app) == nil)
    #expect(app.sent.isEmpty && app.drafts.isEmpty)
    #expect(app.screen.items.first { $0.name == "Search" }?.value == "", "the search box is left empty")
}

@Test func twoWaysToReadANameIsNotARepeat() async throws {
    let app = PretendChat(["Ana", "Ana Maria", "Tom"], rows: 3)
    #expect(try await remembered().find("tell Ana Maria is here", app: "Chat", in: app) == nil)
}

@Test func twoPeopleWithOneNameStopTheRepeat() async throws {
    let app = PretendChat.forPracticeWindow(rows: 8)
    let found = try #require(try await remembered().find("tell Alex hello", app: "Chat", in: app))
    guard case .stopped(let stop) = await run(found, in: app) else { Issue.record("it should stop"); return }
    #expect(try await !stop.becauseTheAppChanged(app), "the AI can't settle this")
    #expect(app.sent.isEmpty && app.drafts.isEmpty)
}

@Test func aSavedTaskSurvivesTheFileAndHoldsNoNames() throws {
    let data = try JSONEncoder().encode(try remembered())
    let text = String(decoding: data, as: UTF8.self)
    #expect(!text.contains("Maya") && !text.contains("late"))
    #expect(try JSONDecoder().decode(SavedTasks.self, from: data) == remembered())
}

@Test func savingTheSameKindTwiceKeepsOneAndYouCanForgetIt() throws {
    var tasks = try remembered()
    _ = tasks.learn("tell Tom hi", plan: try sending("hi", to: "Tom", button: "Send message"), app: "Chat")
    #expect(tasks.list.count == 1)
    #expect(tasks.list[0].steps.contains(#"press button "Send message""#), "the newest wins")
    #expect(tasks.forget(2) == nil && tasks.forget(0) == nil)
    #expect(tasks.forget(1) != nil && tasks.list.isEmpty)
}

// MARK: When the app has changed

private func stopAfterUpdate(_ change: (PretendChat) -> Void) async throws -> (Stop, SavedTasks.Repeat, PretendChat)? {
    let app = PretendChat.forPracticeWindow(rows: 8)
    change(app)
    let found = try #require(try await remembered().find("tell Tom I'm outside", app: "Chat", in: app))
    guard case .stopped(let stop) = await run(found, in: app) else { return nil }
    return (stop, found, app)
}

@Test func aRenamedBoxMeansTheAppChanged() async throws {
    let (stop, _, app) = try #require(try await stopAfterUpdate { $0.messageName = "Write a message" })
    #expect(try await stop.becauseTheAppChanged(app))
    #expect(app.drafts.isEmpty && app.sent.isEmpty)
}

@Test func afterARenamedButtonTheDraftIsTakenBackAndOneMessageGoesOut() async throws {
    let (stop, found, app) = try #require(try await stopAfterUpdate { $0.sendName = "Send message" })
    #expect(try await stop.becauseTheAppChanged(app))
    #expect(app.drafts == [.init(to: "Tom", text: "I'm outside")])
    #expect(try await stop.takeBackWhatWasTyped(for: found.permit, in: app))
    #expect(app.drafts.isEmpty)

    let new = try sending("I'm outside", to: "Tom", button: "Send message")
    var tasks = try remembered()
    #expect(await Runner().run(new, permit: found.permit, in: app) { _ in true } == .done("Told Tom"))
    _ = tasks.learn("tell Tom I'm outside", plan: new, app: "Chat", replacing: found.task)
    #expect(tasks.list.count == 1)
    let again = try #require(try await tasks.find("tell Maya hi", app: "Chat", in: app))
    #expect(await run(again, in: app) == .done("Sent to Maya."))
    #expect(app.sent == [.init(to: "Tom", text: "I'm outside"), .init(to: "Maya", text: "hi")])
}

@Test func wordsThatAreNotFridaysAreLeftAlone() async throws {
    let (stop, found, app) = try #require(try await stopAfterUpdate { $0.sendName = "Send message" })
    let box = try #require(app.screen.items.first { $0.name == "Message" }?.id)
    try app.type(" and one more thing", into: box)
    #expect(try await !stop.takeBackWhatWasTyped(for: found.permit, in: app))
    #expect(app.drafts.count == 1)
}

/// The Send button was pressed, so it may have gone out. It must never be tried again.
@Test func afterAPressItNeverTriesAgain() async throws {
    let (stop, _, app) = try #require(try await stopAfterUpdate { $0.sendIsDead = true })
    app.messageName = "Something else"
    #expect(stop.unprovenRisk == .send)
    #expect(try await !stop.becauseTheAppChanged(app))
}
