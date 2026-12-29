/// What one screen says about a target.
enum Match {
    case one(Item)
    case many(String)
    case none(String)
}

extension Screen {
    /// Finds the one thing with this kind and name.
    func find(_ target: Target) -> Match {
        let sameKind = items.filter { $0.kind == target.kind }
        let matches = sameKind.enumerated().filter { sameName($0.element.name, target.name) }
        if matches.count > 1 { return .many(describeMany(target, places: matches.map(\.offset))) }
        if let match = matches.first { return .one(match.element) }
        let close = sameKind.filter { mightBe($0.name, target.name) }.prefix(5)
        guard !close.isEmpty else { return .none("I don't see \(target)") }
        return .none("I don't see \(target), only \(close.map { quoted($0.name) }.joined(separator: ", "))")
    }
}

/// `places` count from 0.
func describeMany(_ target: Target, places: [Int]) -> String {
    let named = places.map { "\(target.kind.rawValue) \($0 + 1)" }.joined(separator: " and ")
    return "\(places.count) things match \(target): \(named), counting from the top"
}

extension Screen {
    /// Why this isn't the place the plan checked, or `nil` if it is.
    ///
    /// `place` is the title the plan last proved was open. If something is open
    /// and the plan never said what, that is a reason to stop too.
    func isNotAt(_ place: String?) -> String? {
        let titles = items.filter { $0.kind == .title }.map(\.name)
        let shown = titles.map(quoted).joined(separator: ", ")
        guard let place else {
            return titles.isEmpty ? nil : "\(shown) is open, and the plan didn't check that this is the right place"
        }
        if titles.contains(where: { sameName($0, place) }) { return nil }
        return titles.isEmpty ? "\(quoted(place)) is no longer open" : "\(shown) is open, not \(quoted(place))"
    }
}
