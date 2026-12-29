import Foundation

/// What a check found, and the reason in plain words.
///
/// A wrong "yes" is the worst mistake Friday can make, so every doubt is a "no".
public enum Answer: Equatable, Sendable {
    case yes(String)
    case no(String)

    public var isYes: Bool {
        if case .yes = self { true } else { false }
    }
}

extension Screen {
    /// Answers a check from this one screen.
    func answer(_ check: Check) -> Answer {
        // A screen with nothing on it usually means the app is still loading.
        guard !items.isEmpty else { return .no("the screen is empty, so I can't tell") }
        switch check {
        case .see(let target, let value): return see(target, value: value)
        case .gone(let target): return gone(target)
        }
    }

    /// Strict: only the same name counts. "Maya" is not "Maya's mum".
    private func see(_ target: Target, value: String?) -> Answer {
        let matches = items.filter { $0.kind == target.kind && sameName($0.name, target.name) }
        guard !matches.isEmpty else {
            let others = items.filter { $0.kind == target.kind }
            guard !others.isEmpty else { return .no("I don't see \(target), or any other \(target.kind.rawValue)") }
            let shown = others.prefix(5).map { quoted($0.name) }.joined(separator: ", ")
            let more = others.count > 5 ? " and \(others.count - 5) more" : ""
            return .no("I don't see \(target); I see \(shown)\(more)")
        }
        guard let value else { return .yes("I see \(target)") }
        // If two share the name, both must hold it, because I can't tell which one is meant.
        guard let wrong = matches.first(where: { $0.value != value }) else {
            return .yes("\(target) says \(quoted(value))")
        }
        guard let found = wrong.value else { return .no("\(target) has no value to read") }
        return .no("\(target) says \(quoted(found)), not \(quoted(value))")
    }

    /// Careful the other way: anything that might still be it counts as still there.
    private func gone(_ target: Target) -> Answer {
        if let left = items.first(where: { $0.kind == target.kind && mightBe($0.name, target.name) }) {
            return .no("I still see \(left.kind.rawValue) \(quoted(left.name))")
        }
        return .yes("\(target) is gone")
    }
}

/// The same name, apart from spaces around it and invisible direction marks,
/// which some apps add and nobody can see.
func sameName(_ a: String, _ b: String) -> Bool {
    visible(a) == visible(b)
}

/// Whether `name` holds `wanted` as whole words, ignoring capitals and accents.
func mightBe(_ name: String, _ wanted: String) -> Bool {
    func folded(_ text: String) -> String {
        visible(text)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
    func endsWord(_ next: Character?) -> Bool { next.map { !$0.isLetter && !$0.isNumber } ?? true }

    let name = folded(name)
    let wanted = folded(wanted)
    // Nothing left to compare, so it can't be ruled out.
    guard !wanted.isEmpty else { return true }
    var start = name.startIndex
    while let range = name.range(of: wanted, range: start..<name.endIndex) {
        if endsWord(name[..<range.lowerBound].last), endsWord(name[range.upperBound...].first) { return true }
        start = name.index(after: range.lowerBound)
    }
    return false
}

private func visible(_ text: String) -> String {
    var kept = String.UnicodeScalarView()
    kept.append(contentsOf: text.unicodeScalars.filter { !$0.properties.isBidiControl })
    return String(kept).trimmingCharacters(in: .whitespacesAndNewlines)
}
