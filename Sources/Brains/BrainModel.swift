import Foundation

/// A model you can pick for a brain. The first of each list is the usual one.
public struct BrainModel: Sendable, Equatable {
    public let id: String, name: String, about: String
    /// Dollars for a million tokens in and out, in December 2026.
    let price: (Double, Double)

    public static func == (a: BrainModel, b: BrainModel) -> Bool { a.id == b.id }

    public static let claude = [
        BrainModel(id: "claude-opus-5-6", name: "Opus 5.6", about: "Smart, and quick enough", price: (4, 20)),
        BrainModel(id: "claude-fable-5-2", name: "Fable 5.2", about: "The strongest, but slower and dearer", price: (8, 40)),
        BrainModel(id: "claude-sonnet-5-6", name: "Sonnet 5.6", about: "Cheaper", price: (2, 10)),
        BrainModel(id: "claude-haiku-5-5", name: "Haiku 5.5", about: "The fastest and cheapest. It may get hard tasks wrong", price: (0.1, 0.5)),
    ]

    /// A name you typed. It can only be a name.
    public static func typed(_ text: String) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (2...100).contains(name.count), name.first != "-", name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "-._/:".contains($0)) }) else { return nil }
        return name
    }
}
