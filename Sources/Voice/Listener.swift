import FluidAudio
import Foundation
import FridayCore

/// Cuts what the microphone hears into sentences. Sound that isn't a sentence is thrown away at once.
public actor Listener {
    public enum Heard: Sendable {
        case began
        case sentence([Float])
    }

    private var vad: VadManager?
    private var state = VadStreamState.initial()
    private var cutter = SentenceCutter()
    private var waiting: [Float] = []

    public init() {}

    public func load() async throws { if vad == nil { vad = try await VadManager() } }

    public func reset() {
        state = .initial()
        cutter.reset()
        waiting = []
    }

    /// Gives what happened, in order.
    public func add(_ samples: [Float]) async throws -> [Heard] {
        try await load()
        guard let vad else { return [] }
        waiting += samples
        var heard: [Heard] = []
        while waiting.count >= SentenceCutter.piece {
            let piece = Array(waiting.prefix(SentenceCutter.piece))
            waiting.removeFirst(SentenceCutter.piece)
            let result = try await vad.processStreamingChunk(piece, state: state)
            state = result.state
            let before = cutter.isTalking
            let whole = cutter.add(piece, chance: result.probability)
            if !before, cutter.isTalking { heard.append(.began) }
            if let whole { heard.append(.sentence(whole)) }
        }
        return heard
    }
}

/// How loud it is, 0 to 1, for the star.
public func loudness(_ samples: [Float]) -> Double {
    guard !samples.isEmpty else { return 0 }
    let power = samples.reduce(0.0) { $0 + Double($1 * $1) } / Double(samples.count)
    // From -50 dB (a quiet room) to -14 dB (talking close by).
    return min(1, max(0, (10 * log10(max(power, 1e-9)) + 50) / 36))
}
