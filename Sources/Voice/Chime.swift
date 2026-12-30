import AVFoundation
import Foundation

/// Friday's three small sounds, made here: soft, short, and each in its own direction.
@MainActor
public final class Chime {
    public enum Kind: CaseIterable, Sendable { case listen, ask, done, stop }

    private var players: [Kind: AVAudioPlayer] = [:]

    public init() {}

    public func play(_ kind: Kind) {
        if players[kind] == nil { players[kind] = try? AVAudioPlayer(data: wav(Self.make(kind), rate: 44100)) }
        players[kind]?.volume = 0.32
        players[kind]?.currentTime = 0
        players[kind]?.play()
    }

    static func make(_ kind: Kind) -> [Float] {
        // Up: I'm here. Two of the same: a question. A fifth up: done. Down: stopped.
        let notes: [(at: Double, tone: Double)] = switch kind {
        case .listen: [(0, 783.99), (0.07, 1174.66)]
        case .ask: [(0, 880), (0.14, 880)]
        case .done: [(0, 659.26), (0.09, 987.77)]
        case .stop: [(0, 587.33), (0.10, 440)]
        }
        return (0..<Int(44100 * 0.55)).map { place in
            let time = Double(place) / 44100
            return Float(notes.reduce(0.0) { sum, note in
                let t = time - note.at
                guard t > 0 else { return sum }
                let edge = min(1, t / 0.006) * exp(-t * 11)
                return sum + edge * (sin(2 * .pi * note.tone * t) + 0.25 * sin(4 * .pi * note.tone * t) * exp(-t * 18)) * 0.4
            })
        }
    }
}
