import Foundation
import FridayCore
import MacHands
import Testing

@testable import FridayEngine

private let apps = ["Clock", "Reminders", "Calendar", "Calculator", "Notes", "WhatsApp", "Safari", "Voice Memos"].map {
    InstalledApp(name: $0, url: URL(filePath: "/Applications/\($0).app"), bundleID: "test.\($0)")
}

@Test func theRightAppIsPickedWithoutAI() {
    for (said, app) in [
        ("set a timer for 5 minutes", "Clock"), ("remind me to call mum", "Reminders"), ("what is 5 times 3", "Calculator"), ("make a note: buy milk", "Notes"),
        ("whatsapp myself hi", "WhatsApp"), ("remind me on WhatsApp to pay", "WhatsApp"), ("open Safari", "Safari"), ("add a meeting at 3", "Calendar"),
    ] { #expect(Engine.app(for: said, among: apps)?.name == app, "\(said)") }
    for said in ["tell Maya I'm late", "do it", "hello"] { #expect(Engine.app(for: said, among: apps) == nil, "\(said)") }
}

@Test func onlyOpeningNeedsNoAI() {
    #expect(Engine.onlyOpens("Open Safari", "Safari") && Engine.onlyOpens("hey Friday, please open the Voice Memos app", "Voice Memos"))
    #expect(!Engine.onlyOpens("open Safari and search cats", "Safari"))
}

@Test func whatWasUsedAddsUpPerDayAndBrain() {
    var all: [Spent] = []
    all = Spent.adding(BrainAnswer(text: "", tokensIn: 100, tokensOut: 5, dollars: 0.01), from: "A", to: all)
    all = Spent.adding(BrainAnswer(text: "", tokensIn: 50, tokensOut: 5, dollars: 0.02), from: "A", to: all)
    all = Spent.adding(BrainAnswer(text: "", tokensIn: 7, tokensOut: 1), from: "B", to: all)
    #expect(all.count == 2 && all[0].calls == 2 && all[0].tokensIn == 150 && abs(all[0].dollars - 0.03) < 1e-9 && all[0].isPriced && !all[1].isPriced)
}

@Test func whatFridayRemembersIsOnlyForYou() throws {
    let store = Store(URL.temporaryDirectory.appending(path: "friday-test-\(UUID().uuidString)"))
    defer { try? FileManager.default.removeItem(at: store.folder) }
    #expect(store.history().isEmpty)
    try store.save([Entry(said: "hi", app: "Notes", ending: .done, words: "ok", seconds: 1, usedAI: true)])
    #expect(store.history().map(\.said) == ["hi"])
    let mode = try FileManager.default.attributesOfItem(atPath: store.folder.appending(path: "history.json").path)[.posixPermissions] as? Int
    #expect(mode == 0o600)
}

@Test func anAppTheAINamesMustBeHere() {
    #expect(Engine.called("voice memos", among: apps)?.name == "Voice Memos")
    #expect(Engine.called("Apple Notes", among: apps)?.name == "Notes")
    #expect(Engine.called("Spotify", among: apps) == nil && Engine.called("", among: apps) == nil)
}

@Test func smallTalkIsAnsweredAtOnce() async {
    let store = Store(URL.temporaryDirectory.appending(path: "friday-test-\(UUID().uuidString)"))
    defer { try? FileManager.default.removeItem(at: store.folder) }
    var engine = Engine { fatalError("no AI for this") }
    engine.store = store
    let result = await engine.perform("How are you?", stop: StopSignal(), with: .init(tell: { _ in }, agree: { _ in false }, answer: { _ in nil }))
    #expect(result.outcome == .answered("I'm good, thanks. What can I do for you?", usedAI: false))
}

/// Gives its answers in order, and keeps what it was asked.
private actor Script: Brain {
    nonisolated let name = "script"
    private var answers: [String]
    private(set) var prompts: [String] = []
    init(_ answers: [String]) { self.answers = answers }
    func answer(system: String, prompt: String) async throws -> BrainAnswer {
        prompts.append(prompt)
        return BrainAnswer(text: answers.removeFirst(), tokensIn: 1, tokensOut: 1)
    }
}

@Test func wordsWithoutAnAppAreAnsweredOrSentToTheRightOne() async throws {
    let store = Store(URL.temporaryDirectory.appending(path: "friday-test-\(UUID().uuidString)"))
    defer { try? FileManager.default.removeItem(at: store.folder) }
    func way(_ said: String, _ answers: [String], you: String? = nil) async throws -> (Engine.Way, Script) {
        let brain = Script(answers)
        var engine = Engine { brain }
        engine.store = store
        return (try await engine.route(said, among: apps, with: .init(tell: { _ in }, agree: { _ in false }, answer: { _ in you })), brain)
    }
    #expect(try await way("why is the sky blue", ["Because of the air."]).0 == .end(.answered("Because of the air.", usedAI: true)))
    #expect(try await way("record me", ["app \"Voice Memos\""]).0 == .app(apps[7], "record me"))
    #expect(try await way("play a song", ["app \"Spotify\""]).0 == .end(.cannot("That needs Spotify, and I can't find it on this Mac")))
    // You named the app, so the AI isn't asked again.
    let (named, once) = try await way("text Maya I'm late", ["need \"In which app?\""], you: "WhatsApp")
    #expect(named == .app(apps[5], "text Maya I'm late\nin WhatsApp"))
    #expect(await once.prompts.count == 1)
    let (told, twice) = try await way("do it", ["need \"What should I do?\"", "app \"Safari\""], you: "open a new tab")
    #expect(told == .app(apps[6], "do it\nopen a new tab"))
    #expect(await twice.prompts.last?.contains("The user answered: \"open a new tab\"") == true)
    #expect(try await way("do it", ["need \"What should I do?\""]).0 == .end(.unanswered("What should I do?")))
}

@Test func aWebsiteFromTheAIIsCheckedBeforeItOpens() async throws {
    let store = Store(URL.temporaryDirectory.appending(path: "friday-test-\(UUID().uuidString)"))
    defer { try? FileManager.default.removeItem(at: store.folder) }
    func way(_ address: String) async throws -> Engine.Way {
        let brain = Script(["site \"\(address)\""])
        var engine = Engine { brain }
        engine.store = store
        engine.openSite = { site, _, _ in "opened \(site.url.absoluteString)" }
        return try await engine.route("show me cheap flights", among: apps, with: .init(tell: { _ in }, agree: { _ in false }, answer: { _ in nil }))
    }
    #expect(try await way("google.com/search?q=cheap+flights") == .end(.done("opened https://google.com/search?q=cheap+flights", usedAI: true)))
    #expect(try await way("file:///etc/passwd") == .end(.cannot("I don't know that website")))
}

@Test func claudeCodeGetsNothingWithoutYourYes() async {
    let store = Store(URL.temporaryDirectory.appending(path: "friday-test-\(UUID().uuidString)"))
    defer { try? FileManager.default.removeItem(at: store.folder) }
    var engine = Engine { fatalError("no AI for this") }
    engine.store = store
    // Even with "don't ask", this one is delicate.
    engine.asksForClaude = false
    let asked = Asked()
    let result = await engine.perform("Tell Claude Code to delete the old branch", stop: StopSignal(), with: .init(tell: { _ in }, agree: { await asked.add($0); return false }, answer: { _ in nil }))
    #expect(result.outcome == .stopped("I didn't send it"))
    #expect(await asked.all.map(\.what) == ["Delete the old branch"])
}

private actor Asked {
    var all: [Question] = []
    func add(_ one: Question) { all.append(one) }
}

/// An AI that can see. It keeps the pictures it was given.
private actor Seer: Brain {
    nonisolated let name = "Seer"
    private(set) var pictures: [Data] = [], prompts: [String] = []
    private let first: String
    init(first: String = "look") { self.first = first }
    func answer(system: String, prompt: String) async throws -> BrainAnswer { BrainAnswer(text: first) }
    func answer(system: String, prompt: String, picture: Data) async throws -> BrainAnswer {
        pictures.append(picture)
        prompts.append(prompt)
        return BrainAnswer(text: "It wants your **work email**.")
    }
}

private func looking(_ brain: any Brain, _ store: Store) -> Engine {
    var engine = Engine { brain }
    engine.store = store
    engine.frontWindow = { blocked in
        if blocked.contains("test.bank") { throw NoLook() }
        return FrontWindow(app: "Google Chrome") { Data("picture".utf8) }
    }
    return engine
}
private struct NoLook: Error {}

@Test func whenYouAskHerToLookSheLooksOnce() async throws {
    let store = Store(URL.temporaryDirectory.appending(path: "friday-test-\(UUID().uuidString)"))
    defer { try? FileManager.default.removeItem(at: store.folder) }
    let brain = Seer()
    let outcome = try await looking(brain, store).look("What should I fill here?", with: .init(tell: { _ in }, agree: { _ in Issue.record("you already asked"); return false }, answer: { _ in nil }))
    #expect(outcome == .answered("It wants your work email.", usedAI: true))
    #expect(await brain.pictures.count == 1)
    let sent = try String(contentsOf: store.lastSent, encoding: .utf8)
    #expect(sent.contains("What should I fill here?") && sent.contains("one picture of the window of Google Chrome"))
}

@Test func whenTheAIWantsToLookYouAreAskedFirst() async throws {
    let store = Store(URL.temporaryDirectory.appending(path: "friday-test-\(UUID().uuidString)"))
    defer { try? FileManager.default.removeItem(at: store.folder) }
    for yes in [false, true] {
        let brain = Seer(), asked = Asked()
        let way = try await looking(brain, store).route("is this one any good?", among: apps, with: .init(tell: { _ in }, agree: { await asked.add($0); return yes }, answer: { _ in nil }))
        #expect(way == .end(yes ? .answered("It wants your work email.", usedAI: true) : .stopped("I didn't look")))
        #expect(await brain.pictures.count == (yes ? 1 : 0))
        #expect(await asked.all.map(\.description) == ["Look at Google Chrome? One picture of its window goes to Seer"])
    }
}

@Test func anAIThatCantSeeSaysSo() async throws {
    let store = Store(URL.temporaryDirectory.appending(path: "friday-test-\(UUID().uuidString)"))
    defer { try? FileManager.default.removeItem(at: store.folder) }
    let outcome = try await looking(Script([]), store).look("look at my screen", with: .init(tell: { _ in }, agree: { _ in true }, answer: { _ in nil }))
    guard case .cannot(let why) = outcome else { Issue.record("\(outcome)"); return }
    #expect(why.contains("can't look at pictures"))
}
