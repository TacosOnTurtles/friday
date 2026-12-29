/// Whether you spoke to Friday, by the words alone. "Friday" is also a day, so only "hey Friday" and
/// "hello Friday" at the very start count, and never "Hello, Friday is fine".
public enum WakeWord {
    /// What came after "hey Friday": `nil` if you didn't mean Friday, and "" if you only called.
    public static func request(in heard: String) -> String? {
        let words = heard.split(whereSeparator: \.isWhitespace)
        func plain(_ place: Int) -> String {
            place < words.count ? folded(String(words[place])).filter { $0.isLetter } : ""
        }
        // How a speech model may write it.
        guard ["hey", "hay", "hi", "hello", "ok", "okay", "hej"].contains(plain(0)), ["friday", "fridays", "fryday", "fridey"].contains(plain(1)) else { return nil }
        // "Hello, Friday works for me": here it is the day.
        let day: Set = ["is", "was", "will", "works", "morning", "evening", "night", "afternoon", "sounds", "would", "at", "for", "or", "and", "the", "after", "before", "suits", "should", "might"]
        guard !day.contains(plain(2)) else { return nil }
        return words.dropFirst(2).joined(separator: " ").trimming { ",.!?-– ".contains($0) }.capitalizedFirst
    }

    /// You changed your mind while Friday waits for an answer.
    public static func isNeverMind(_ heard: String) -> Bool {
        ["never mind", "nevermind", "cancel", "stop", "forget it", "forget about it", "cancel that", "cancel it", "leave it"].contains(Words(heard).list.filter { !["friday", "please", "oh", "no", "just"].contains($0) }.joined(separator: " "))
    }

    /// Only a clear yes or no, for answering a question out loud. Anything else is `nil`, and is asked again.
    public static func answer(in heard: String) -> Bool? {
        let words = heard.lowercased().split { !$0.isLetter && $0 != "'" }.map(String.init)
        guard !words.isEmpty, words.count <= 5 else { return nil }
        let no: Set = ["no", "nope", "don't", "dont", "stop", "cancel", "wait", "not", "never", "nahi", "nako", "mat"]
        if words.contains(where: no.contains) { return false }
        let yes: Set = ["yes", "yeah", "yep", "sure", "okay", "ok", "send", "haan", "ha", "ho", "please", "go", "ahead", "it", "do"]
        return ["yes", "yeah", "yep", "sure", "send", "haan", "ho", "okay", "ok"].contains(words[0]) && words.allSatisfy(yes.contains) ? true : nil
    }
}

extension String {
    fileprivate func trimming(_ drop: (Character) -> Bool) -> String {
        guard let first = firstIndex(where: { !drop($0) }), let last = lastIndex(where: { !drop($0) }) else { return "" }
        return String(self[first...last])
    }
    fileprivate var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
