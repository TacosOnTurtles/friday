import Foundation

/// One thing you asked for, and how it went.
public struct Entry: Codable, Equatable, Identifiable, Sendable {
    public enum Ending: String, Codable, Sendable { case done, stopped, cannot, unanswered }

    public var id = UUID()
    public var said: String
    public var app: String
    public var ending: Ending
    public var words: String
    public var date = Date()
    public var seconds: Double
    public var usedAI: Bool
    /// How it was done. Older entries don't say.
    public var way: Approach?

    public init(said: String, app: String, ending: Ending, words: String, seconds: Double, usedAI: Bool, way: Approach? = nil) {
        (self.said, self.app, self.ending, self.words, self.seconds, self.usedAI, self.way) = (said, app, ending, words, seconds, usedAI, way)
    }
}

/// What the AI calls of one day added up to, for one brain.
public struct Spent: Codable, Equatable, Identifiable, Sendable {
    public var id: String { "\(day.timeIntervalSince1970) \(brain)" }
    public var day: Date
    public var brain: String
    public var calls = 0, tokensIn = 0, tokensOut = 0
    public var dollars = 0.0
    /// False if some of it has no known price.
    public var isPriced = true

    public init(day: Date, brain: String) { (self.day, self.brain) = (day, brain) }

    public static func adding(_ answer: BrainAnswer, from brain: String, on date: Date = Date(), to all: [Spent]) -> [Spent] {
        var all = all
        let day = Calendar.current.startOfDay(for: date)
        if !all.contains(where: { $0.day == day && $0.brain == brain }) { all.append(Spent(day: day, brain: brain)) }
        for place in all.indices where all[place].day == day && all[place].brain == brain {
            all[place].calls += 1
            all[place].tokensIn += answer.tokensIn
            all[place].tokensOut += answer.tokensOut
            all[place].dollars += answer.dollars ?? 0
            if answer.dollars == nil { all[place].isPriced = false }
        }
        return Array(all.suffix(400))
    }
}
