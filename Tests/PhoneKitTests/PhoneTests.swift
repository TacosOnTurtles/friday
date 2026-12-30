import Brains
import Foundation
import FridayCore
import Network
import Testing
@testable import MacLink
@testable import PhoneKit

@MainActor private final class FakeHands: PhoneHands {
    var opened: [String] = [], did: [String] = []
    var people = ["mum": ("Mum", "+91 98765 43210"), "sam": ("Sam", "98765 11111")]
    func remind(_ what: String, at date: Date?) async throws -> Did { did.append("remind \(what)"); return Did("Reminder set: \(what)") { self.did.append("undone") } }
    func event(_ title: String, at date: Date, minutes: Int) async throws -> Did { did.append("event \(title) \(minutes)"); return Did("In your calendar: \(title)") }
    func timer(_ seconds: Int) async throws -> Did { did.append("timer \(seconds)"); return Did("Timer set") }
    func alarm(_ date: Date) async throws -> Did { did.append("alarm \(Calendar.current.component(.hour, from: date))"); return Did("Alarm set") }
    func agenda(_ day: Order.Day) async throws -> String { throw PhoneTrouble("I'm not allowed to see your calendar") }
    func number(of who: String) async -> (name: String, number: String)? { people[who.lowercased()] }
    func open(_ url: URL) async -> Bool { opened.append(url.absoluteString); return true }
}
@MainActor private final class FakeEars: PhoneEars {
    var says: [String] = []
    func listen(_ language: String) -> AsyncThrowingStream<Heard, any Error> { AsyncThrowingStream { go in if !says.isEmpty { go.yield(.words(says.removeFirst())) }; go.finish() } }
    func stop() {}
}
@MainActor private final class FakeMouth: PhoneMouth {
    var said: [String] = []
    func say(_ words: String, voice: String, speed: Double) async { said.append(words) }
    func hush() {}
}
private struct FakeBrain: Brain {
    let name = "Fake"
    func answer(system: String, prompt: String) async throws -> BrainAnswer { BrainAnswer(text: "**You said** \(prompt.suffix(30))", tokensIn: 10, tokensOut: 5) }
}
private final class Safe: @unchecked Sendable { var all: [String: String] = [:] }

@MainActor private struct Stage {
    let hands = FakeHands(), ears = FakeEars(), mouth = FakeMouth(), folder = URL.temporaryDirectory.appending(path: UUID().uuidString), safe = Safe()
    let phone: Phone
    init(brain: Bool = true) {
        let safe = safe
        phone = Phone(hands: hands, ears: ears, mouth: mouth, store: PhoneStore(folder), vault: .init(read: { safe.all[$0] }, save: { safe.all[$1] = $0 }, forget: { safe.all[$0] = nil }), brain: brain ? { @Sendable in $0 == "mac" ? nil : FakeBrain() } : nil)
    }
    func until(_ what: @MainActor () -> Bool) async { for _ in 0..<400 where !what() { try? await Task.sleep(for: .milliseconds(10)) }; #expect(what()) }
    func say(_ said: String) async -> Turn? { phone.say(said); await until { !phone.isBusy }; return phone.turns.last }
}

@Test @MainActor func itDoesWhatYouSayWithoutAI() async {
    let one = Stage()
    #expect(await one.say("remind me to buy milk")?.answer == "Reminder set: Buy milk" && one.phone.canUndo == one.phone.turns.last?.id)
    one.phone.undo()
    await one.until { one.phone.turns.last?.answer == "Undone" }
    #expect(one.hands.did == ["remind Buy milk", "undone"] && one.phone.canUndo == nil)
    _ = await one.say("set a timer for ten minutes")
    #expect(one.hands.did.last == "timer 600" && one.phone.spending.isEmpty)
    // Refused by you in Settings: said, not hidden.
    #expect(await one.say("what's on my calendar today")?.ending == .failed)
}

@Test @MainActor func aMessageIsWrittenButNeverSent() async {
    let one = Stage()
    #expect(await one.say("write a WhatsApp message to Mum that I'll be late")?.answer.contains("You press send") == true)
    #expect(one.hands.opened == ["whatsapp://send?phone=919876543210&text=I%27ll%20be%20late"])
    // A number without its country could be somebody else's.
    _ = await one.say("write a WhatsApp message to Sam that I'll be late")
    #expect(one.hands.opened.last == "whatsapp://send?text=I%27ll%20be%20late")
    _ = await one.say("text Mum: a&b=c")
    #expect(one.hands.opened.last == "sms:+919876543210&body=A%26b%3Dc")
    #expect(await one.say("call Zoe")?.ending == .failed && one.hands.opened.count == 3)
}

@Test @MainActor func itAsksForWhatIsMissing() async {
    let one = Stage()
    _ = await one.say("wake me up")
    #expect(one.phone.missing == "At what time?")
    #expect(await one.say("at 6")?.answer == "Alarm set" && one.phone.turns.count == 1 && one.hands.did == ["alarm 6"])
    _ = await one.say("set a timer")
    _ = await one.say("never mind")
    #expect(one.phone.missing == nil && one.hands.did.count == 1)
}

@Test @MainActor func itAnswersAndCounts() async {
    let one = Stage()
    #expect(await one.say("why is the sky blue")?.answer.hasPrefix("You said") == true && one.phone.spending.first?.tokensIn == 10)
    #expect(await one.say("good morning")?.answer.hasPrefix("Good morning!") == true && one.phone.spending.first?.calls == 1)
    // Not known by any AI here, so none is asked.
    #expect(await one.say("what's the weather tomorrow")?.link?.host() == "www.google.com" && one.phone.spending.first?.calls == 1)
    #expect(one.mouth.said.isEmpty)
    one.ears.says = ["why is grass green"]
    one.phone.listen()
    await one.until { one.mouth.said.count == 1 }
    #expect(one.phone.history.count == 4)
    #expect(Phone(hands: one.hands, ears: one.ears, mouth: one.mouth, store: PhoneStore(one.folder), vault: .empty).history.count == 4)
}

@Test @MainActor func keysStayInTheVault() async throws {
    let one = Stage()
    try one.phone.save("sk-test-123\n", for: "openai")
    #expect(one.safe.all["openai"] == "sk-test-123" && one.phone.settings.brain == "openai")
    #expect(try !String(contentsOf: one.folder.appending(path: "settings.json"), encoding: .utf8).contains("sk-test"))
    one.phone.removeKey("openai")
    #expect(one.safe.all.isEmpty && one.phone.settings.brain == "apple")
}

/// The whole way: words on the phone, a question from the Mac, your yes, and the end.
@Test(.timeLimit(.minutes(1))) @MainActor func theMacDoesIt() async throws {
    let pairing = Pairing(mac: "Mac"), (open, opened) = AsyncStream.makeStream(of: Bool.self), (heard, feed) = AsyncStream.makeStream(of: ToMac.self)
    let host = try LinkHost(pairing, isOpen: { opened.yield($0) }) { line in
        Task {
            line.send(.hello(version: 1, mac: "Mac", brain: "Claude")); line.send(.plan(PlanUse(fiveHours: .init(used: 0.3, resets: .now), week: nil, asOf: .now)))
            for await one in line.incoming {
                feed.yield(one)
                switch one {
                case .ask(let id, let said) where said.contains("WhatsApp"): line.send(.step(id: id, "Opened WhatsApp")); line.send(.agree(id: id, question: 4, title: "Send this to Sam?", message: "Hi", yes: "Send"))
                case .ask(let id, let said) where said.contains("locked"): line.send(.locked(id: id))
                case .think(let id, _, let prompt, _): line.send(.ended(id: id, words: "About \(prompt)", went: true))
                case .ask(let id, _): line.send(.missing(id: id, question: 5, "Which list?"))
                case .yes(let id, 4, let yes): line.send(.ended(id: id, words: yes ? "Sent" : "I didn't send it", went: yes))
                case .words(let id, 5, let words): line.send(.ended(id: id, words: "Added to \(words ?? "")", went: true))
                default: break
                }
            }
        }
    }
    defer { host.close() }
    for await isOpen in open where isOpen { break }
    let one = Stage()
    one.phone.macPort = host.port
    #expect(await one.say("on my Mac, open Notes")?.ending == .failed)
    try one.phone.pair(pairing.code)
    one.phone.say("on my Mac, WhatsApp Sam hi")
    await one.until { one.phone.agreeing != nil }
    #expect(one.phone.agreeing?.message == "Hi" && one.phone.mac == .here(brain: "Claude") && one.phone.plan?.fiveHours?.used == 0.3)
    // Unclear words are no yes.
    one.phone.say("hmm maybe")
    #expect(one.phone.agreeing != nil)
    one.phone.say("yes")
    await one.until { !one.phone.isBusy }
    #expect(one.phone.turns.last?.answer == "Sent" && one.phone.turns.last?.steps == ["Opened WhatsApp"] && one.phone.turns.last?.by == "Mac")
    one.phone.say("on my mac add eggs")
    await one.until { one.phone.missing != nil }
    one.phone.say("Shopping")
    await one.until { !one.phone.isBusy }
    #expect(one.phone.turns.last?.answer == "Added to Shopping")
    // Behind a locked screen the Mac presses nothing, but can still answer.
    #expect(await one.say("on my Mac, open the locked one")?.answer == "Your Mac is locked, so I can't use its apps")
    one.phone.settings.brain = "mac"
    let answer = await one.say("why is a door locked")
    #expect(answer?.ending == .answered && answer?.answer.hasSuffix("why is a door locked") == true)
    // The line breaks in the middle.
    one.phone.say("on my Mac, WhatsApp Sam hi")
    await one.until { one.phone.agreeing != nil }
    one.phone.stop()
    #expect(one.phone.turns.last?.answer == "Stopped" && !one.phone.isBusy && one.phone.agreeing == nil)
    one.phone.forgetMac()
    #expect(one.safe.all.isEmpty && one.phone.mac == .none)
    _ = heard
}

/// Apple's real AI on this Mac, where there is one. It must answer, not refuse.
@Test(.enabled(if: AppleBrain.trouble == nil), .timeLimit(.minutes(1))) func applesAIAnswers() async throws {
    for (said, part) in [("What is the capital of Australia?", "Canberra"), ("Who wrote Hamlet?", "Shakespeare")] {
        let sent = PhoneTalk.prompt(said, isSmall: true)
        // It never answers twice the same way, so it gets three tries.
        var isRight = false
        for _ in 0..<3 where !isRight { isRight = try await AppleBrain().answer(system: sent.system, prompt: sent.prompt).text.contains(part) }
        #expect(isRight, "\(said)")
    }
}

@Test func anAnswerStartsWithTheAnswer() {
    #expect(PhoneTalk.read("Sure, here is the answer:\n\nCanberra.") == "Canberra." && PhoneTalk.read("Sure, that works.") == "Sure, that works." && PhoneTalk.read(" ") == "I don't have an answer to that.")
}

/// Siri asks without opening the app, so nothing is said out loud and no other app is opened.
@Test @MainActor func siriGetsAnAnswer() async {
    let one = Stage()
    #expect(await one.phone.quietly("remind me to buy milk") == "Reminder set: Buy milk")
    #expect(await one.phone.quietly("open YouTube") == "Open me for that, because it needs another app" && one.hands.opened.isEmpty)
    #expect(await one.phone.quietly("set a timer").hasSuffix("Please say it all in one go"))
    #expect(await one.phone.quietly("why is the sky blue").contains("sky blue") && one.mouth.said.isEmpty && !one.phone.isBusy)
}

@Test @MainActor func aPictureShowsAtOnceThatItWorks() async {
    let one = Stage()
    one.phone.ask(about: Data([1]), words: { "Pay by Friday" }, "What is this about?")
    #expect(one.phone.isBusy && one.phone.turns.last?.said == "What is this about?")
    await one.until { !one.phone.isBusy }
    #expect(one.phone.turns.last?.answer.contains("What is this about?") == true)
}

/// The try to reach the old Mac ends after the new one is there. It must not count any more.
@Test(.timeLimit(.minutes(1))) @MainActor func anOldMacComesTooLate() async throws {
    let (open, opened) = AsyncStream.makeStream(of: Bool.self), (met, meet) = AsyncStream.makeStream(of: NWConnection.self)
    // Takes the call, and never says a word.
    let silent = try NWListener(using: .tcp)
    silent.stateUpdateHandler = { if $0 == .ready { opened.yield(true) } }
    silent.newConnectionHandler = { $0.start(queue: .global()); meet.yield($0) }
    silent.start(queue: .global())
    let new = Pairing(mac: "New"), host = try LinkHost(new, isOpen: { opened.yield($0) }) { line in Task { line.send(.hello(version: 1, mac: "New", brain: "Claude")); for await _ in line.incoming {} } }
    defer { silent.cancel(); host.close() }
    var count = 0
    for await isOpen in open where isOpen { count += 1; if count == 2 { break } }
    let one = Stage()
    one.phone.macPort = silent.port?.rawValue
    try one.phone.pair(Pairing(mac: "Old").code)
    var old: NWConnection?
    for await line in met { old = line; break }
    one.phone.forgetMac()
    one.phone.macPort = host.port
    try one.phone.pair(new.code)
    await one.until { one.phone.mac == .here(brain: "Claude") }
    old?.cancel()
    try await Task.sleep(for: .milliseconds(400))
    #expect(one.phone.mac == .here(brain: "Claude"))
}

@Test @MainActor func aNumberYouSayNeedsNoContacts() async {
    let one = Stage()
    #expect(await one.say("text 98765 11111 saying see you at five")?.answer == "Your message to 98765 11111 is written in Messages. You press send.")
    #expect(one.hands.opened.last == "sms:9876511111&body=See%20you%20at%20five")
    #expect(await one.say("call 98765 11111")?.answer == "Calling 98765 11111" && one.hands.opened.last == "tel:9876511111")
}
