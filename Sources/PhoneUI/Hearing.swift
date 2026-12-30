import AVFoundation
import FridayCore
import PhoneKit
import Speech

/// Apple's speech to text, on this iPhone. The sound never leaves it. It stops when you stop talking.
@MainActor
public final class Hearing: PhoneEars {
    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var out: AsyncThrowingStream<Heard, any Error>.Continuation?
    private var quiet: Task<Void, Never>?
    private var heard = ""

    public init() {}

    public static func languages() -> [(id: String, name: String)] {
        SFSpeechRecognizer.supportedLocales().filter { SFSpeechRecognizer(locale: $0)?.supportsOnDeviceRecognition == true }.map { ($0.identifier, Locale.current.localizedString(forIdentifier: $0.identifier) ?? $0.identifier) }.sorted { $0.1 < $1.1 }
    }

    public func listen(_ language: String) -> AsyncThrowingStream<Heard, any Error> {
        close()
        let (stream, out) = AsyncThrowingStream.makeStream(of: Heard.self)
        self.out = out
        heard = ""
        Task { do { try await open(language) } catch { end(error) } }
        return stream
    }

    /// Takes what was said so far.
    public func stop() {
        guard let request else { return end(nil) }
        engine?.inputNode.removeTap(onBus: 0); engine?.stop()
        request.endAudio()
        wait(0.8)
    }

    private func open(_ language: String) async throws {
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw PhoneTrouble("I'm not allowed to use the microphone yet. You can turn it on in the Settings app, under Friday") }
        guard await withCheckedContinuation({ go in SFSpeechRecognizer.requestAuthorization(answer(go)) }) else { throw PhoneTrouble("I'm not allowed to turn speech into text yet. You can turn it on in the Settings app, under Friday") }
        // You may have changed your mind while you were asked.
        guard out != nil else { return }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)) ?? SFSpeechRecognizer(), recognizer.isAvailable else { throw PhoneTrouble("I can't hear that language yet") }
        guard recognizer.supportsOnDeviceRecognition else { throw PhoneTrouble("This iPhone can't hear that language without the internet yet. Add it under Settings, General, Keyboard, Dictation, or pick another one") }
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .duckOthers, .allowBluetoothHFP])
        try session.setActive(true)
        #endif
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.contextualStrings = ["Friday", "Hey Friday", "WhatsApp", "on my Mac"]
        request.addsPunctuation = true
        let engine = AVAudioEngine(), format = engine.inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0, let out else { throw PhoneTrouble("There is no microphone") }
        engine.inputNode.installTap(onBus: 0, bufferSize: 1024, format: format, block: tap(request, out))
        engine.prepare()
        do { try engine.start() } catch { throw PhoneTrouble("The microphone didn't start. Is a call going on?") }
        (self.engine, self.request) = (engine, request)
        task = recognizer.recognitionTask(with: request, resultHandler: result { [weak self] words, isFinal, error in self?.got(words, isFinal, error) })
        wait(7)
    }

    private func got(_ words: String?, _ isFinal: Bool, _ error: (any Error)?) {
        guard task != nil else { return }
        if let words, !words.isEmpty, words != heard {
            heard = words
            out?.yield(.words(words))
            // Long enough to think of a word, short enough not to wait for.
            wait(1.3)
        }
        // "No speech" is no trouble.
        if isFinal || error != nil { end(heard.isEmpty && error != nil && (error as? NSError)?.code != 1110 ? PhoneTrouble("I couldn't hear that. Please try again") : nil) }
    }

    private func wait(_ seconds: Double) {
        quiet?.cancel()
        quiet = Task { try? await Task.sleep(for: .seconds(seconds)); if !Task.isCancelled { end(nil) } }
    }

    private func end(_ error: (any Error)?) {
        let out = out
        close()
        if let error { out?.finish(throwing: error) } else { out?.finish() }
    }

    private func close() {
        quiet?.cancel(); quiet = nil
        let old = task
        (task, out) = (nil, nil)
        old?.cancel()
        if let engine { engine.inputNode.removeTap(onBus: 0); engine.stop() }
        (engine, request) = (nil, nil)
    }
}

// Made outside of the main actor, because the phone calls them on its own threads.
private func answer(_ go: CheckedContinuation<Bool, Never>) -> @Sendable (SFSpeechRecognizerAuthorizationStatus) -> Void { { go.resume(returning: $0 == .authorized) } }
private func tap(_ request: SFSpeechAudioBufferRecognitionRequest, _ out: AsyncThrowingStream<Heard, any Error>.Continuation) -> AVAudioNodeTapBlock {
    nonisolated(unsafe) let request = request
    return { buffer, _ in
        request.append(buffer)
        guard let data = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
        let sum = UnsafeBufferPointer(start: data, count: Int(buffer.frameLength)).reduce(0) { $0 + $1 * $1 }
        out.yield(.loud(min(1, Double((sum / Float(buffer.frameLength)).squareRoot()) * 9)))
    }
}
private func result(_ got: @escaping @MainActor @Sendable (String?, Bool, (any Error)?) -> Void) -> @Sendable (SFSpeechRecognitionResult?, (any Error)?) -> Void {
    { result, error in
        let words = result?.bestTranscription.formattedString, isFinal = result?.isFinal == true
        Task { @MainActor in got(words, isFinal, error) }
    }
}

/// The iPhone's own voice.
@MainActor
public final class Speaking: NSObject, PhoneMouth, AVSpeechSynthesizerDelegate {
    private let speaker = AVSpeechSynthesizer()
    private var going: CheckedContinuation<Void, Never>?

    public override init() { super.init(); speaker.delegate = self }

    /// The best ones first. More can be added in the phone's settings.
    public static func voices() -> [(id: String, name: String, about: String)] {
        AVSpeechSynthesisVoice.speechVoices().filter { ["en", "hi", "mr"].contains($0.language.prefix(2)) && !$0.voiceTraits.contains(.isNoveltyVoice) }
            .sorted { ($0.quality.rawValue, $1.name) > ($1.quality.rawValue, $0.name) }
            .map { ($0.identifier, $0.name, (Locale.current.localizedString(forIdentifier: $0.language) ?? $0.language) + ($0.quality == .default ? "" : $0.quality == .premium ? ", best" : ", better")) }
    }

    public func say(_ words: String, voice: String, speed: Double) async {
        hush()
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        let one = AVSpeechUtterance(string: words)
        // Hindi words need a voice that can read them.
        let isIndian = words.unicodeScalars.contains { (0x0900...0x097F).contains($0.value) }
        let picked = AVSpeechSynthesisVoice(identifier: voice)
        one.voice = isIndian && picked?.language.hasPrefix("en") != false ? AVSpeechSynthesisVoice(language: "hi-IN") : picked ?? Self.voices().first { $0.about.hasSuffix("best") }.flatMap { AVSpeechSynthesisVoice(identifier: $0.id) } ?? AVSpeechSynthesisVoice(language: "en-IN")
        one.rate = min(AVSpeechUtteranceMaximumSpeechRate, AVSpeechUtteranceDefaultSpeechRate * Float(1 + (speed - 1) * 0.35))
        await withCheckedContinuation { go in
            going = go
            speaker.speak(one)
        }
        #if os(iOS)
        if going == nil, !speaker.isSpeaking { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        #endif
    }

    public func hush() {
        if speaker.isSpeaking { speaker.stopSpeaking(at: .immediate) }
        let go = going
        going = nil
        go?.resume()
    }

    private func ended() { let go = going; going = nil; go?.resume() }
    public nonisolated func speechSynthesizer(_ speaker: AVSpeechSynthesizer, didFinish words: AVSpeechUtterance) { Task { @MainActor in ended() } }
}
