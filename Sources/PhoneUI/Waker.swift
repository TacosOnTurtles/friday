import AVFoundation
import FridayCore
import PhoneKit
import Speech
import Synchronization
import Voice

/// Listens for "Hey Friday" on this iPhone. A small model finds where somebody talks, and only that is turned into words. Nothing is kept.
@MainActor
public final class Waker: PhoneWaker {
    private let listener = Listener(), print = VoicePrint()
    private var work: Task<Void, Never>?
    private var out: AsyncStream<Overheard>.Continuation?

    public init() {}

    public func open(_ language: String) async throws -> AsyncStream<Overheard> {
        close()
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw PhoneTrouble("I'm not allowed to use the microphone. You can turn it on in the Settings app, under Friday") }
        let ears = AppleEars(language: language)
        do { try await ears.load { _ in } } catch { throw PhoneTrouble("\(error)") }
        do { try await listener.load() } catch { throw PhoneTrouble("I need the internet once for this, to get a small model of 1 MB") }
        try Task.checkCancellation()
        await listener.reset()
        let (pieces, feed) = AsyncStream.makeStream(of: [Float].self, bufferingPolicy: .bufferingNewest(400))
        let (stream, out) = AsyncStream.makeStream(of: Overheard.self, bufferingPolicy: .bufferingNewest(4))
        try PhoneMic.shared.open(.waker, Self.samples(feed))
        self.out = out
        work = Task { [listener] in
            var since = Date.now
            for await piece in pieces {
                guard let heard = try? await listener.add(piece) else { continue }
                for one in heard {
                    switch one {
                    case .began: since = .now
                    case .sentence(let sound):
                        // The next words may come while these are read.
                        let began = since
                        Task { out.yield(Overheard((try? await ears.words(in: sound)) ?? "", sound: sound, since: began)) }
                    }
                }
            }
        }
        return stream
    }

    public func close() {
        PhoneMic.shared.close(.waker)
        work?.cancel(); work = nil
        out?.finish(); out = nil
    }

    public func learn(_ sentences: [[Float]]) async throws -> [Float] {
        do { return try await print.learn(sentences) } catch { throw PhoneTrouble("I need the internet once for this, to get a small model of 13 MB") }
    }

    public func isSame(_ sound: [Float], as mine: [Float]) async -> Bool {
        guard let voice = try? await print.numbers(of: sound) else { return false }
        return VoicePrint.likeness(voice, mine) >= VoicePrint.same
    }

    /// The microphone's format can change on the way, with headphones.
    private nonisolated static func samples(_ feed: AsyncStream<[Float]>.Continuation) -> PhoneMic.Hear {
        final class Now: Sendable { let one = Mutex<(rate: Double, channels: UInt32, convert: Converter)?>(nil) }
        let now = Now()
        return { buffer in
            let format = buffer.format
            nonisolated(unsafe) let buffer = buffer
            let samples: [Float] = now.one.withLock { one in
                if one == nil || one!.rate != format.sampleRate || one!.channels != format.channelCount {
                    guard let to = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false), let new = Converter(format, to) else { return [] }
                    one = (format.sampleRate, format.channelCount, new)
                }
                return one!.convert(buffer)
            }
            if !samples.isEmpty { feed.yield(samples) }
        }
    }
}
