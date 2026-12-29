import Foundation
import Voice

/// Kokoro in its own program: that it speaks, and that Friday survives its crash. Nothing is played.
func tryHelper() async throws -> Bool {
    let helper = VoiceHelper(.kokoro, program: URL(filePath: CommandLine.arguments[0]), arguments: ["speak"])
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

/// Downloads the other models into a folder, and checks each: the voices speak, and both ears write down what they hear.
func tryModels(in folder: String) async throws -> Bool {
    LocalModels.folder = URL(filePath: folder)
    let clock = ContinuousClock()
    func timed<T>(_ what: String, _ work: () async throws -> T) async rethrows -> T {
        let start = clock.now
        defer { print("  \(what): \((clock.now - start).formatted(.units(allowed: [.seconds, .milliseconds])))") }
        return try await work()
    }
    let ultra = ParakeetEars(.ultra), redux = ParakeetEars()
    print("Ultra here: \(LocalModels.isHere("ultra"))")
    try await timed("Ultra downloaded and ready") { try await ultra.load { _ in } }
    print("Ultra here: \(LocalModels.isHere("ultra")), at \(LocalModels.place(of: "ultra")!.path)")
    var good = true
    for voice in [LocalVoice.phonon, .supertonic] {
        try await timed("\(voice) downloaded") { try await voice.download { _ in } }
        print("\(voice) here: \(LocalModels.isHere(voice.rawValue)), at \(LocalModels.place(of: voice.rawValue)!.path)")
        let helper = VoiceHelper(voice, program: URL(filePath: CommandLine.arguments[0]), arguments: ["speak", folder])
        try await timed("\(voice) ready") { try await helper.load { _ in } }
        var said = voice.voices.map { ($0.id, "The note is written. I sent it to yourself at seven thirty.") }
        if voice == .supertonic { said += [("F1", "Guten Morgen, die Notiz ist geschrieben und der Wecker steht auf sieben Uhr."), ("M1", "Buenos días, la nota está escrita y ya puedes leerla en tu teléfono.")] }
        for (id, words) in said {
            let sound = try await timed(id) { try await helper.say(words, voice: id, speed: 1) }
            let samples = resampled(sound.samples, from: sound.rate, to: 16000)
            let (a, b) = (try await ultra.words(in: samples), try await redux.words(in: samples))
            print("    said:  \(words)\n    Ultra: \(a)\n    Redux: \(b)   (\(String(format: "%.1f", Double(samples.count) / 16000)) s)")
            good = good && a.lowercased().contains(words.contains("Notiz") ? "notiz" : words.contains("nota") ? "nota" : "note")
        }
        if voice == .supertonic {
            // Parakeet has no Hindi, so the Mac's own ears check that.
            let words = "नमस्ते, आपका नोट लिख दिया गया है और अलार्म सात बजे का है।"
            let sound = try await timed("Hindi") { try await helper.say(words, voice: "F1", speed: 1) }
            do { print("    said:  \(words)\n    Apple: \(try await AppleEars(language: "hi-IN").words(in: resampled(sound.samples, from: sound.rate, to: 16000)))") } catch { print("    Apple couldn't listen: \(error)") }
        }
        await helper.end()
    }
    return good
}
