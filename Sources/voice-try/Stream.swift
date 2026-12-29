import Foundation
import FridayCore
import Voice

/// One long stream of sound, as if from a microphone: noise, sentences and pauses. No microphone, no loudspeaker.
func tryStream() async throws -> Bool {
    let kokoro = KokoroMouth(), ears = ParakeetEars(), print1 = VoicePrint(), listener = Listener()
    func said(_ text: String, _ voice: String) async throws -> [Float] {
        let sound = try await kokoro.say(text, voice: voice, speed: 1)
        return resampled(sound.samples, from: sound.rate, to: 16000)
    }
    func room(_ seconds: Double) -> [Float] { (0..<Int(seconds * 16000)).map { _ in Float.random(in: -0.003...0.003) } }

    let lines = [("Hey Friday, open the calendar.", "af_heart"), ("The meeting is on Friday.", "am_michael"), ("Hello Friday. What is forty eight times twelve?", "bf_emma")]
    var stream = room(2)
    for (text, voice) in lines { stream += try await said(text, voice) + room(1.6) }
    var found: [String] = []
    // In pieces as small as a microphone's.
    for start in stride(from: 0, to: stream.count, by: 1600) {
        for case .sentence(let sound) in try await listener.add(Array(stream[start..<min(start + 1600, stream.count)])) { found.append(try await ears.words(in: sound)) }
    }
    for one in found { print("  cut out: \(one)  → \(WakeWord.request(in: one) ?? "not for Friday")") }
    let isCut = found.count == 3 && WakeWord.request(in: found[0]) != nil && WakeWord.request(in: found[1]) == nil && WakeWord.request(in: found[2]) != nil
    print(isCut ? "✓ 3 sentences, the right 2 for Friday" : "✗ the stream wasn't cut right")

    print("\nWhose voice")
    let mine = try await print1.learn([
        try await said("I would like you to know my voice, so that nobody else can ask for things.", "am_michael"),
        try await said("The weather in the hills is often colder than in the city.", "am_michael"),
        try await said("Please read this sentence slowly and clearly.", "am_michael"),
    ])
    var least = 1.0, most = 0.0
    for voice in ["am_michael", "am_fenrir", "bm_george", "af_heart", "bf_emma"] {
        for text in ["Hey Friday, open the calendar.", "Hello Friday, make a note that I should call the bank."] {
            let likeness = VoicePrint.likeness(mine, try await print1.numbers(of: try await said(text, voice)))
            if voice == "am_michael" { least = min(least, likeness) } else { most = max(most, likeness) }
            print("  \(voice): \(likeness.formatted(.number.precision(.fractionLength(2))))")
        }
    }
    let isTold = least > VoicePrint.same && most < VoicePrint.same
    print("\(isTold ? "✓" : "✗") the same voice at least \(least.formatted(.number.precision(.fractionLength(2)))), others at most \(most.formatted(.number.precision(.fractionLength(2)))), the line is \(VoicePrint.same)")

    let mac = try await MacMouth.shared.say("Hey Friday, what is the time?", voice: "", speed: 1)
    let heard = try await ears.words(in: resampled(mac.samples, from: mac.rate, to: 16000))
    let isHeard = WakeWord.request(in: heard) != nil
    print("\n\(isHeard ? "✓" : "✗") the Mac's own voice, read back: \(heard)")
    return isCut && isTold && isHeard
}
