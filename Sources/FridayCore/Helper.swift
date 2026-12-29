import Foundation

/// Called only when Friday is stuck and some buttons have no name. It looks at one covered picture and
/// says what those buttons are. That is all it can do: the plan, the permit and the checks stay the same,
/// and you are asked before a button is pressed that only a picture gave a name.
enum Helper {
    /// Added to such a name, so it is never mistaken for the app's own.
    static let mark = " (from a picture)"

    static let instructions = """
        You see one window of a Mac app. Red numbers mark buttons that have no name. Grey boxes cover private things.
        For each number, say what the button does, as the app would call it: one to three words. If you aren't sure, write unsure.
        If a button sends, deletes, pays, buys, posts or calls, that word must be in the name.
        Answer with one line per number and nothing else, such as:
        1: Add Photo
        2: unsure
        """

    static func read(_ answer: String) -> [Int: String] {
        var names: [Int: String] = [:]
        for line in answer.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2, let number = Int(parts[0]), !parts[1].isEmpty, parts[1].count <= 40, folded(parts[1]) != "unsure",
                parts[1].allSatisfy({ $0.isLetter || $0.isNumber || $0 == " " || $0 == "-" }), !names.values.contains(parts[1] + mark)
            else { continue }
            names[number] = parts[1] + mark
        }
        return names
    }
}
