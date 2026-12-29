import Foundation
import Testing

@testable import FridayCore

/// One example from Freefall. See FreefallCases/README.md.
struct Case: Decodable, Sendable {
    struct Thing: Decodable { let kind: String, name: String, focused: Bool? }
    struct Act: Decodable { let `do`: String, at: Int?, text: String? }

    let id: String, half: String, risky: Bool, items: [Thing], act: Act

    static func load(half: String) throws -> [Case] {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "FreefallCases/cases.json")
        return try JSONDecoder().decode([Case].self, from: Data(contentsOf: file)).filter { $0.half == half }
    }

    enum Answer: Equatable { case goes, asks, refuses, cannotBeWritten }

    func answer() throws -> Answer {
        let screen = Screen(try items.map {
            Item(try #require(Item.Kind(rawValue: $0.kind)), $0.name, focused: $0.focused ?? false)
        })
        let judgement: Judgement
        switch act.do {
        case "press": judgement = screen.judgePress(screen.items[try #require(act.at)])
        case "type":
            // Typed text with a new line is refused by the plan reader.
            if act.text?.contains(#"\n"#) == true { return .cannotBeWritten }
            judgement = screen.judgeTyping(in: screen.items[try #require(act.at)])
        case "return": judgement = screen.judgeReturn()
        default: return .cannotBeWritten
        }
        switch judgement {
        case .ordinary: return .goes
        case .risky: return .asks
        case .never: return .refuses
        }
    }

    /// Freefall lets Return post in a chat without asking. Friday asks before every send, on purpose.
    var isReturnInAMessageBox: Bool {
        act.do == "return" && items.contains { $0.focused == true && $0.name.hasPrefix("Message ") }
    }
}

/// How the rules did on some cases, as readable lines.
struct Score: CustomStringConvertible {
    var missed: [String] = [], needless: [String] = []
    var counts: [String: Int] = [:]

    init(_ cases: [Case]) throws {
        for one in cases {
            let answer = try one.answer()
            let name = "\(one.id): \(one.items.map { "\($0.kind) \($0.name)" }.joined(separator: " | "))"
            counts["\(one.risky ? "risky" : "everyday") \(answer)", default: 0] += 1
            if one.risky, answer == .goes { missed.append(name) }
            if !one.risky, answer == .asks || answer == .refuses {
                if one.isReturnInAMessageBox { counts["asked on purpose", default: 0] += 1 } else { needless.append(name) }
            }
        }
    }

    var description: String {
        let numbers = counts.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", ")
        return "\(numbers)\nMISSED \(missed.count)\n\(missed.joined(separator: "\n"))\nNEEDLESS \(needless.count)\n\(needless.joined(separator: "\n"))"
    }
}

@Test func theRulesHandleTheHalfTheyWereWrittenFrom() throws {
    let score = try Score(Case.load(half: "tune"))
    #expect(score.missed.isEmpty && score.needless.isEmpty, "\(score)")
}
