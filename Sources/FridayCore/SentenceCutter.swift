/// Finds where you start and stop talking, in a stream of sound. Keeps only what it needs.
public struct SentenceCutter: Sendable {
    /// Sound comes in pieces of this many samples, 16,000 a second: about a quarter of a second.
    public static let piece = 4096

    /// How many quiet pieces end a sentence. Three is about 0.8 seconds, so you may breathe.
    public var quietEnds = 3
    /// Nobody asks for something for longer than this.
    public var longest = 20 * 16000

    private var before: [Float] = []
    private var sentence: [Float] = []
    private var quiet = 0
    public private(set) var isTalking = false

    public init() {}

    /// `chance` is how sure the detector is that somebody talks, 0 to 1. Gives the whole sentence when it has ended.
    public mutating func add(_ samples: [Float], chance: Float) -> [Float]? {
        if isTalking {
            sentence += samples
            quiet = chance < 0.35 ? quiet + 1 : 0
            guard quiet >= quietEnds || sentence.count >= longest else { return nil }
            let whole = sentence
            reset()
            return whole
        }
        if chance >= 0.5 {
            isTalking = true
            // The first sound of a word is often before the detector notices.
            sentence = before + samples
            before = []
        } else {
            before = Array((before + samples).suffix(2 * Self.piece))
        }
        return nil
    }

    public mutating func reset() {
        before = []
        sentence = []
        quiet = 0
        isTalking = false
    }
}
