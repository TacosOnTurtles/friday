import Foundation
import Voice

/// Kokoro in its own program: that it speaks, and that Friday survives its crash. Nothing is played.
func tryHelper() async throws -> Bool {
    let helper = KokoroHelper(program: URL(filePath: CommandLine.arguments[0]), arguments: ["speak"])
    let clock = ContinuousClock()
    for text in ["Hi, I'm Friday.", "The note is written.", "Sent to yourself."] {
        let start = clock.now
        let sound = try await helper.say(text, voice: "af_heart", speed: 1)
        print("  \(text) \(sound.samples.count) samples after \((clock.now - start).formatted(.units(allowed: [.seconds, .milliseconds])))")
    }
    let sound = try await helper.say("Hello Friday.", voice: "bf_emma", speed: 1)
    let heard = try await ParakeetEars().words(in: resampled(sound.samples, from: sound.rate, to: 16000))
    print("  read back: \(heard)")
    // As the Apple bug would do it, in the middle of a sentence.
    async let broken: Void = { _ = try await helper.say("This sentence is quite long, so that there is time enough to stop the program before it is over.", voice: "af_heart", speed: 1) }()
    try await Task.sleep(for: .milliseconds(150))
    await helper.crash()
    var fell = false
    do { try await broken } catch { fell = true; print("  crashed: \(error)") }
    let again = try await helper.say("I am back.", voice: "af_heart", speed: 1)
    print("\(fell && !again.samples.isEmpty ? "✓" : "✗") it fell, Friday didn't, and the next sentence worked")
    await helper.end()
    return fell && !again.samples.isEmpty && heard.lowercased().contains("friday")
}
