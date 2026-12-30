import Foundation

/// Asks for something that is missing, and waits for your words. Your hands stay free: if you say nothing, it asks once more, and then leaves it.
@MainActor
public struct AskAloud {
    /// Whether it listens now, for the screen.
    let show: (_ isListening: Bool) -> Void
    /// `nil`: it doesn't speak, so the question is only shown.
    let say: ((String) async -> Void)?
    /// One sentence, or `nil` if nobody said anything in that many seconds.
    let listen: (Double) async -> String?
    /// How long it waits for you to begin, each time.
    let patience: Double

    public init(patience: Double = 12, show: @escaping (Bool) -> Void, say: ((String) async -> Void)?, listen: @escaping (Double) async -> String?) {
        (self.patience, self.show, self.say, self.listen) = (patience, show, say, listen)
    }

    /// `nil`: no answer.
    public func answer(to question: String) async -> String? {
        for words in [question, "I didn't hear you. \(question)"] {
            if let say {
                show(false)
                await say(words)
            }
            guard !Task.isCancelled else { return nil }
            show(true)
            var end = Date.now.addingTimeInterval(patience)
            while !Task.isCancelled, end > .now {
                guard let heard = await listen(end.timeIntervalSinceNow) else {
                    // Without a microphone it comes back at once.
                    try? await Task.sleep(for: .seconds(min(0.3, max(0, end.timeIntervalSinceNow))))
                    continue
                }
                guard !Task.isCancelled else { return nil }
                if let answer = WakeWord.reply(in: heard) { return answer }
                // "I'll answer": from here you have the whole time again.
                end = .now.addingTimeInterval(patience)
            }
            guard !Task.isCancelled else { return nil }
        }
        return nil
    }
}
