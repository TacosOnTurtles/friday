import CoreGraphics
import Testing

@testable import MacHands

@Test func escTwiceStopsButOnceDoesNot() {
    var takeover = Takeover(mouse: .zero)
    #expect(takeover.pressedEsc(at: 10) == nil)
    #expect(takeover.pressedEsc(at: 10.9) == "you pressed Esc twice")
}

@Test func twoSlowPressesOfEscAreNotAStop() {
    var takeover = Takeover(mouse: .zero)
    #expect(takeover.pressedEsc(at: 10) == nil)
    #expect(takeover.pressedEsc(at: 12) == nil)
    #expect(takeover.pressedEsc(at: 12.5) == "you pressed Esc twice", "the second slow press counts as a new first one")
}

@Test func takingTheMouseStopsButABumpDoesNot() {
    let takeover = Takeover(mouse: .zero)
    #expect(takeover.why(mouse: CGPoint(x: 5, y: 0), buttonIsDown: false) == nil)
    #expect(takeover.why(mouse: CGPoint(x: 40, y: 0), buttonIsDown: false) == "you moved the mouse")
    #expect(takeover.why(mouse: .zero, buttonIsDown: true) == "you clicked the mouse")
}

@Test func nothingIsTouchedAfterAStop() {
    let stop = StopSignal()
    stop.stop("first")
    stop.stop("second")
    #expect(stop.why == "first")
    let hands = AppHands.forThisProcess(stop: stop)
    #expect(throws: CancellationError.self) { try hands.keyNow(.enter) }
    #expect(throws: CancellationError.self) { try hands.read() }
}

@Test func lettersAreNeverCutInHalf() {
    let text = "Zoë 👩‍👩‍👧 and a much longer line than one part 👍🏽"
    let parts = AppHands.parts(of: text)
    #expect(parts.joined() == text)
    #expect(parts.count > 1)
    #expect(parts.flatMap { Array($0) } == Array(text))
}
