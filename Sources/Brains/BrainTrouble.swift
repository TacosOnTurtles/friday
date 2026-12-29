/// Why there is no answer from the AI, in words for you.
public struct BrainTrouble: Error, Equatable, CustomStringConvertible {
    public let description: String
    init(_ why: String) { description = why }
}

/// The model that writes plans.
public let plannerModel = "claude-opus-5-6"
