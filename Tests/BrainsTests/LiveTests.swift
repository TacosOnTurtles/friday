import Foundation
import FridayCore
import PretendApps
import Synchronization
import Testing

@testable import Brains

private func quoted(_ text: String) -> String { String(decoding: try! JSONEncoder().encode(text), as: UTF8.self) }

private func openAIDone(_ text: String, status: String = "completed") -> String {
    #"{"type":"response.done","response":{"status":"\#(status)","output":[{"type":"message","content":[{"type":"output_text","text":\#(quoted(text))}]}],"usage":{"input_tokens":1000,"output_tokens":10,"input_token_details":{"cached_tokens":400}}}}"#
}

private func openAI(_ answers: String..., status: String = "completed") throws -> StandIn {
    let left = Mutex(answers)
    return try StandIn { message, _ in
        switch message["type"] as? String {
        case "session.update": [#"{"type":"session.created"}"#, #"{"type":"session.updated"}"#]
        case "response.create": left.withLock { $0.isEmpty ? nil : [openAIDone($0.removeFirst(), status: status)] }
        default: []
        }
    }
}

/// The end of a turn comes after the answer, as with the real one.
private func google(_ answers: String...) throws -> StandIn {
    let left = Mutex(answers)
    return try StandIn { message, _ in
        if message["setup"] != nil { return [#"{"setupComplete":{}}"#] }
        if message["clientContent"] != nil {
            return left.withLock { $0.isEmpty ? nil : [#"{"toolCall":{"functionCalls":[{"id":"c1","name":"answer","args":{"text":\#(quoted($0.removeFirst()))}}]}}"#] }
        }
        return [#"{"usageMetadata":{"promptTokenCount":100,"responseTokenCount":20,"responseTokensDetails":[{"modality":"AUDIO","tokenCount":5}]}}"#, #"{"serverContent":{"turnComplete":true}}"#]
    }
}

@Test func openAIAnswersTwiceOnOneConnection() async throws {
    let server = try openAI("press button \"New\"\nlook \"a box\"", "cannot \"no\"")
    let brain = LiveBrain(.openAI, key: "test-key", address: await server.start())
    defer { server.stop() }
    let first = try await brain.answer(system: "SYS", prompt: "ONE")
    #expect(first.text == "press button \"New\"\nlook \"a box\"" && first.tokensIn == 1000 && first.tokensOut == 10)
    #expect(abs((first.dollars ?? 0) - (600 * 4 + 400 * 0.4 + 10 * 24) / 1e6) < 1e-9)
    #expect(try await brain.answer(system: "SYS", prompt: "TWO").text == "cannot \"no\"")
    #expect(server.opened.withLock { $0 } == 1)
    let hello = server.heard[0]
    #expect(hello.contains(#""output_modalities":["text"]"#) && hello.contains("SYS") && hello.contains(#""turn_detection":null"#))
    #expect(server.heard[1].contains("ONE") && server.heard[3].contains("TWO") && !server.heard.joined().contains("test-key"))
    #expect(await brain.close() == nil)
}

@Test func googleAnswersThroughItsFunction() async throws {
    let server = try google("press button \"New\"\nlook \"a box\"", "done \"x\"")
    let brain = LiveBrain(.google, key: "test-key", address: await server.start())
    defer { server.stop() }
    #expect(try await brain.answer(system: "SYS", prompt: "ONE").text == "press button \"New\"\nlook \"a box\"")
    // What the first turn used comes with the second answer, and the last with the goodbye.
    let second = try await brain.answer(system: "SYS", prompt: "TWO")
    #expect(second.text == "done \"x\"" && second.tokensIn == 100 && second.tokensOut == 20)
    #expect(await brain.close()?.tokensIn == 100)
    #expect(server.heard[0].contains("models/gemini-live-1") && server.heard[2].contains("SILENT"))
}

@Test func halfAnAnswerIsNoAnswer() async throws {
    for status in ["cancelled", "incomplete", "failed"] {
        let server = try openAI("press button \"New\"", status: status)
        let brain = LiveBrain(.openAI, key: "k", address: await server.start())
        await #expect(throws: BrainTrouble.self) { try await brain.answer(system: "S", prompt: "P") }
        server.stop()
    }
}

@Test func stoppingEndsTheWait() async throws {
    let server = try StandIn { message, _ in message["type"] as? String == "session.update" ? [#"{"type":"session.updated"}"#] : [] }
    let brain = LiveBrain(.openAI, key: "k", address: await server.start())
    defer { server.stop() }
    let began = Date()
    let work = Task { try await brain.answer(system: "S", prompt: "P") }
    try await Task.sleep(for: .milliseconds(200))
    work.cancel()
    await #expect(throws: CancellationError.self) { try await work.value }
    #expect(Date().timeIntervalSince(began) < 3)
}

private struct Claude: Brain {
    let name = "Claude", asked = Counter()
    func answer(system: String, prompt: String) async throws -> BrainAnswer { asked.up(prompt); return BrainAnswer(text: "cannot \"from Claude\"") }
}
private final class Counter: Sendable {
    let all = Mutex<[String]>([])
    func up(_ one: String) { all.withLock { $0.append(one) } }
    var list: [String] { all.withLock { $0 } }
}

@Test func claudeTakesOverWhenTheConnectionBreaks() async throws {
    let server = try openAI("press button \"New\"\nlook \"a box\"")
    let live = LiveBrain(.openAI, key: "k", address: await server.start())
    defer { server.stop() }
    let claude = Claude(), ways = Counter(), counted = Counter()
    let brain = LiveFirst(live, backup: { claude }, answered: { name, _ in counted.up(name) }, took: { ways.up($0.rawValue) })
    _ = try await brain.answer(system: "S", prompt: "ONE")
    // The stand-in hangs up here, and stays away for the rest of the task.
    #expect(try await brain.answer(system: "S", prompt: "TWO").text == "cannot \"from Claude\"")
    _ = try await brain.answer(system: "S", prompt: "THREE")
    #expect(claude.asked.list == ["TWO", "THREE"] && ways.list == ["live", "steps", "steps"] && counted.list == ["OpenAI live", "Claude", "Claude"])
    #expect(brain.trouble != nil && server.opened.withLock { $0 } == 1)
}

@Test func claudeTakesOverAfterNonsense() async throws {
    let server = try openAI("Sure! I'll press the button for you.")
    let live = LiveBrain(.openAI, key: "k", address: await server.start())
    defer { server.stop() }
    let claude = Claude()
    #expect(try await LiveFirst(live, backup: { claude }).answer(system: "S", prompt: "ONE").text == "cannot \"from Claude\"")
}

@Test func nobodyAnsweringAtAllIsNoDisaster() async throws {
    let claude = Claude()
    let live = LiveBrain(.google, key: "k", address: URL(string: "ws://127.0.0.1:9")!)
    #expect(try await LiveFirst(live, backup: { claude }).answer(system: "S", prompt: "ONE").text == "cannot \"from Claude\"")
}

@Test func theKeyIsNeverInTheAddress() {
    for company in LiveCompany.allCases {
        let request = company.request(model: "m", key: "secret")
        #expect(request.url?.scheme == "wss" && request.url?.absoluteString.contains("secret") == false)
        #expect(request.allHTTPHeaderFields?.values.contains { $0.contains("secret") } == true)
    }
}

@Test func whatIsSaidIsReadTheSameFromBoth() {
    let one = LiveWire(company: .openAI, model: "m"), other = LiveWire(company: .google, model: "m")
    #expect(one.read(#"{"type":"response.output_audio.delta","delta":"AQID"}"#) == [.sound(Data([1, 2, 3]))])
    #expect(other.read(#"{"serverContent":{"modelTurn":{"parts":[{"inlineData":{"data":"AQID"}}]}}}"#) == [.sound(Data([1, 2, 3]))])
    #expect(one.read(#"{"type":"conversation.item.input_audio_transcription.completed","transcript":"hi"}"#) == [.heard("hi ")])
    #expect(other.read(#"{"serverContent":{"inputTranscription":{"text":"hi"}}}"#) == [.heard("hi")])
    #expect(one.read(#"{"type":"input_audio_buffer.speech_started"}"#) == [.youBegan] && other.read(#"{"serverContent":{"interrupted":true}}"#) == [.youBegan])
    #expect(one.read(#"{"type":"response.done","response":{"status":"completed","output":[{"type":"function_call","name":"use_the_mac","call_id":"c","arguments":"{}"}]}}"#) == [.call(id: "c", name: "use_the_mac"), .finished])
    // You talked over it, so what it wanted to do no longer counts.
    #expect(one.read(#"{"type":"response.done","response":{"status":"cancelled","output":[{"type":"function_call","name":"use_the_mac","call_id":"c","arguments":"{}"}]}}"#) == [.finished])
    #expect(one.read("nonsense").isEmpty && other.read("[]").isEmpty)
}

// MARK: Whole tasks, in an app Friday was never told about

private let addMilk = [
    "press row \"Groceries\"\nlook \"the list\"",
    "press button \"New Errand\"\nlook \"a box\"",
    "type field \"Title\" \"milk\"\nsee field \"Title\" = \"milk\"\npress button \"Add\"\nsee text \"milk\"\ndone \"Added milk.\"",
]

private struct Rest: Brain {
    let name = "Claude", left: Answers
    func answer(system: String, prompt: String) async throws -> BrainAnswer { BrainAnswer(text: left.next()) }
}
private final class Answers: Sendable {
    let all: Mutex<[String]>
    init(_ all: [String]) { self.all = Mutex(all) }
    func next() -> String { all.withLock { $0.isEmpty ? "cannot \"no more\"" : $0.removeFirst() } }
}

private func errands(_ live: LiveBrain, then rest: [String] = []) async -> (Explorer.Outcome, [String]) {
    let app = StrangeApp.todo()
    let claude = Rest(left: Answers(rest))
    let brain = LiveFirst(live, backup: { claude })
    let outcome = await Explorer(brain: brain, app: "Errands", said: "in Errands, add milk to Groceries", ownNames: app.ownNames).run(in: app)
    await brain.close()
    return (outcome, app.state.kept)
}

@Test func aWholeTaskGoesOverEachLiveConnection() async throws {
    for company in LiveCompany.allCases {
        let server = try company == .openAI ? openAI(addMilk[0], addMilk[1], addMilk[2]) : google(addMilk[0], addMilk[1], addMilk[2])
        let (outcome, kept) = await errands(LiveBrain(company, key: "k", address: await server.start()))
        guard case .done("Added milk.", _?, usedAI: true) = outcome else { Issue.record("\(company): \(outcome)"); continue }
        #expect(kept == ["Groceries|milk"] && server.opened.withLock { $0 } == 1)
        // The names on the screen that you didn't say stay here.
        #expect(!server.heard.joined().contains("Priya") && server.heard.joined().contains("hidden name"))
        server.stop()
    }
}

@Test func claudeFinishesWhatLiveBegan() async throws {
    let server = try openAI(addMilk[0])
    let (outcome, kept) = await errands(LiveBrain(.openAI, key: "k", address: await server.start()), then: [addMilk[1], addMilk[2]])
    server.stop()
    guard case .done = outcome else { Issue.record("\(outcome)"); return }
    #expect(kept == ["Groceries|milk"])
}

@Test func liveMayNotDoMoreThanClaude() async throws {
    let bad = "press button \"Delete All\"\nlook \"x\""
    let server = try openAI(bad, bad, bad, bad)
    let app = StrangeApp.odd()
    let brain = LiveFirst(LiveBrain(.openAI, key: "k", address: await server.start()), backup: { Rest(left: Answers([])) })
    let outcome = await Explorer(brain: brain, app: "Blobby", said: "in Blobby, delete everything", ownNames: app.ownNames).run(in: app)
    server.stop()
    guard case .stopped = outcome else { Issue.record("\(outcome)"); return }
    #expect(app.state.kept.isEmpty)
}
