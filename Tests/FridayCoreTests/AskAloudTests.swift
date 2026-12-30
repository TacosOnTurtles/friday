import Foundation
import Testing

@testable import FridayCore

@MainActor private final class Room {
    /// What is said each time it listens. `nil`: nothing.
    var says: [String?]
    var said: [String] = [], turns: [Bool] = [], listened = 0
    init(_ says: [String?]) { self.says = says }

    func ask(aloud: Bool = true, patience: Double = 0.05) -> AskAloud {
        AskAloud(patience: patience, show: { self.turns.append($0) }, say: aloud ? { self.said.append($0) } : nil) { seconds in
            self.listened += 1
            if let next = self.says.isEmpty ? nil : self.says.removeFirst() { return next }
            try? await Task.sleep(for: .seconds(seconds))
            return nil
        }
    }
}

@Test @MainActor func itAsksAndTakesWhatYouSay() async {
    let room = Room(["From Mumbai."])
    #expect(await room.ask().answer(to: "Where are you flying from?") == "From Mumbai.")
    #expect(room.said == ["Where are you flying from?"])
    #expect(room.turns == [false, true], "first it speaks, then it listens")
}

@Test @MainActor func itAsksOnceMoreAndThenLeavesIt() async {
    let late = Room([nil, "Mumbai"])
    #expect(await late.ask().answer(to: "From where?") == "Mumbai")
    #expect(late.said == ["From where?", "I didn't hear you. From where?"])
    let nobody = Room([])
    #expect(await nobody.ask().answer(to: "From where?") == nil)
    #expect(nobody.said.count == 2 && nobody.turns == [false, true, false, true])
}

@Test @MainActor func sayingThatYouWillAnswerIsNoAnswer() async {
    let room = Room(["Yes, answer.", "Hey Friday", "Mumbai"])
    #expect(await room.ask().answer(to: "From where?") == "Mumbai")
    #expect(room.said.count == 1 && room.listened == 3)
}

@Test @MainActor func withoutAVoiceItOnlyListens() async {
    let room = Room(["Mumbai"])
    #expect(await room.ask(aloud: false).answer(to: "From where?") == "Mumbai")
    #expect(room.said.isEmpty && room.turns == [true])
}

@Test @MainActor func aMicrophoneThatIsGoneDoesNotKeepItBusy() async {
    var count = 0
    let ask = AskAloud(patience: 0.4, show: { _ in }, say: nil) { _ in count += 1; return nil }
    #expect(await ask.answer(to: "From where?") == nil)
    #expect(count <= 6)
}

@Test @MainActor func takenBackItSaysNothingMore() async {
    let room = Room([])
    let task = Task { await room.ask(patience: 5).answer(to: "From where?") }
    try? await Task.sleep(for: .milliseconds(50))
    task.cancel()
    #expect(await task.value == nil)
    #expect(room.said.count == 1)
}
