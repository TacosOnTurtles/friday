import FridayCore
import Testing

private let piece = [Float](repeating: 0.1, count: SentenceCutter.piece)

@Test func aSentenceEndsAfterAPauseAndKeepsItsBeginning() {
    var cutter = SentenceCutter()
    #expect(cutter.add(piece, chance: 0.1) == nil)
    #expect(cutter.add(piece, chance: 0.9) == nil)
    #expect(cutter.isTalking)
    #expect(cutter.add(piece, chance: 0.1) == nil)
    #expect(cutter.add(piece, chance: 0.9) == nil, "a short breath doesn't end it")
    #expect(cutter.add(piece, chance: 0) == nil)
    #expect(cutter.add(piece, chance: 0) == nil)
    #expect(cutter.add(piece, chance: 0)?.count == 7 * SentenceCutter.piece)
    #expect(!cutter.isTalking)
}

@Test func silenceIsNotKept() {
    var cutter = SentenceCutter()
    for _ in 0..<1000 { #expect(cutter.add(piece, chance: 0.2) == nil) }
    _ = cutter.add(piece, chance: 0.9)
    for _ in 0..<2 { _ = cutter.add(piece, chance: 0) }
    #expect(cutter.add(piece, chance: 0)?.count == 6 * SentenceCutter.piece, "at most half a second from before")
}

@Test func aTelevisionThatNeverStopsIsCut() {
    var cutter = SentenceCutter()
    var pieces = 0
    while cutter.add(piece, chance: 1) == nil { pieces += 1 }
    #expect(pieces * SentenceCutter.piece <= 20 * 16000)
}
