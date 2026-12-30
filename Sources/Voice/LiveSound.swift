#if os(macOS)
import AVFoundation
import FridayCore

/// The microphone and the loudspeaker at once, for talking live. The Mac takes Friday's own voice out of
/// what it hears, so you can talk over it. Where that doesn't work, it doesn't listen while it speaks.
@MainActor
public final class LiveSound {
    private var engine: AVAudioEngine?
    private let player = AVAudioPlayerNode()
    private var watch: (any NSObjectProtocol)?
    private var left = 0, turn = 0
    public private(set) var hearsItselfNot = false

    public init() {}

    public var isPlaying: Bool { left > 0 }

    /// `rate`: samples a second for `hear`, which gets 16-bit samples and how loud they are, 0 to 1.
    public func open(rate: Double, lost: @escaping @Sendable () -> Void, _ hear: @escaping @Sendable (Data, Double) -> Void) throws {
        close()
        guard Microphone.isAllowed else { throw VoiceTrouble("Friday isn't allowed to use the microphone") }
        let engine = AVAudioEngine(), mic = engine.inputNode
        do {
            try mic.setVoiceProcessingEnabled(true)
            // Your music only gets a little quieter.
            mic.voiceProcessingOtherAudioDuckingConfiguration = .init(enableAdvancedDucking: false, duckingLevel: .min)
            hearsItselfNot = true
        } catch { hearsItselfNot = false }
        let from = mic.outputFormat(forBus: 0)
        guard from.sampleRate > 0, from.channelCount > 0, let to = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false),
            let convert = Converter(from, to, onlyFirst: true), let speech = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 24000, channels: 1, interleaved: false)
        else { throw VoiceTrouble("There is no microphone") }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: speech)
        mic.installTap(onBus: 0, bufferSize: 2048, format: from, block: tap(convert) { hear(pcm($0), loudness($0)) })
        engine.prepare()
        do { try engine.start() } catch {
            engine.detach(player)
            throw VoiceTrouble("The microphone didn't start: \(error.localizedDescription)")
        }
        self.engine = engine
        player.play()
        watch = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { _ in lost() }
    }

    /// 24,000 samples a second, 16 bits.
    public func play(_ sound: Data) {
        let samples = floats(sound)
        guard engine?.isRunning == true, !samples.isEmpty, let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 24000, channels: 1, interleaved: false),
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))
        else { return }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: $0.count) }
        left += 1
        let mine = turn
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack, completionHandler: played { [weak self] in
            guard let self, turn == mine else { return }
            left -= 1
        })
    }

    /// Stops talking at once.
    public func quiet() {
        turn += 1
        left = 0
        guard engine?.isRunning == true else { return }
        player.stop()
        player.play()
    }

    public func close() {
        turn += 1
        left = 0
        if let watch { NotificationCenter.default.removeObserver(watch) }
        watch = nil
        guard let engine else { return }
        engine.inputNode.removeTap(onBus: 0)
        player.stop()
        engine.stop()
        engine.detach(player)
        self.engine = nil
    }
}

/// Made outside of any actor, because the Mac calls it on a sound thread.
private func played(_ then: @escaping @MainActor @Sendable () -> Void) -> @Sendable (AVAudioPlayerNodeCompletionCallbackType) -> Void {
    { _ in Task { @MainActor in then() } }
}

/// Samples from -1 to 1 as 16-bit numbers, and back.
func pcm(_ samples: [Float]) -> Data {
    samples.map { Int16(max(-1, min(1, $0)) * 32767).littleEndian }.withUnsafeBytes { Data($0) }
}

func floats(_ data: Data) -> [Float] {
    data.withUnsafeBytes { raw in (0..<raw.count / 2).map { Float(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self))) / 32768 } }
}
#endif
