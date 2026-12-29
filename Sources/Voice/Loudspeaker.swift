import AVFoundation

/// Plays Friday's voice and its small sounds.
@MainActor
public final class Loudspeaker {
    private var player: AVAudioPlayer?
    private var turn = 0

    public init() {}

    /// Comes back when it has been said, or was cut off.
    public func play(_ samples: [Float], rate: Double) async throws {
        try await play(wav(samples, rate: rate))
    }

    /// Any sound file, such as the MP3 of a voice service.
    public func play(_ file: Data) async throws {
        stop()
        let player = try AVAudioPlayer(data: file)
        self.player = player
        turn += 1
        let mine = turn
        guard player.play() else { throw VoiceTrouble("The sound didn't play") }
        while turn == mine, player.isPlaying { try? await Task.sleep(for: .milliseconds(40)) }
        if turn == mine { self.player = nil }
    }

    public func stop() {
        turn += 1
        player?.stop()
        player = nil
    }

    public var isPlaying: Bool { player != nil }
}

/// Samples as a sound file in memory.
public func wav(_ samples: [Float], rate: Double) -> Data {
    var data = Data()
    func add<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
    let bytes = UInt32(samples.count * 2)
    data.append(contentsOf: Array("RIFF".utf8)); add(36 + bytes); data.append(contentsOf: Array("WAVEfmt ".utf8))
    add(UInt32(16)); add(UInt16(1)); add(UInt16(1)); add(UInt32(rate)); add(UInt32(rate) * 2); add(UInt16(2)); add(UInt16(16))
    data.append(contentsOf: Array("data".utf8)); add(bytes)
    for sample in samples { add(Int16(max(-1, min(1, sample)) * 32767)) }
    return data
}
