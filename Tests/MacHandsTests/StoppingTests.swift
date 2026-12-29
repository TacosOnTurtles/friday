import CoreGraphics
import Testing

@testable import MacHands

private func feed(_ takeover: inout Takeover, _ time: Double, esc: Bool = false, x: Double = 0, click: Bool = false) -> String? {
    takeover.why(at: time, escIsDown: esc, mouse: CGPoint(x: x, y: 0), buttonIsDown: click)
}

@Test func escTwiceStopsButOnceDoesNot() {
    var takeover = Takeover(mouse: .zero)
    #expect(feed(&takeover, 0, esc: true) == nil)
    #expect(feed(&takeover, 0.1, esc: true) == nil, "holding it is one press")
    #expect(feed(&takeover, 0.2) == nil)
    #expect(feed(&takeover, 0.3, esc: true) == "you pressed Esc twice")
}

@Test func twoSlowPressesOfEscAreNotAStop() {
    var takeover = Takeover(mouse: .zero)
    #expect(feed(&takeover, 0, esc: true) == nil)
    #expect(feed(&takeover, 0.1) == nil)
    #expect(feed(&takeover, 2, esc: true) == nil)
}

@Test func takingTheMouseStopsButABumpDoesNot() {
    var takeover = Takeover(mouse: .zero)
    #expect(feed(&takeover, 0, x: 5) == nil)
    #expect(feed(&takeover, 1, x: 40) == "you moved the mouse")
    #expect(feed(&takeover, 2, click: true) == "you clicked the mouse")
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
