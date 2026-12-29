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
