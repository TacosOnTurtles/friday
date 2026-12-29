import Foundation
import FridayCore

/// What Friday remembers, in files that only you can read. Nothing here leaves this Mac.
public struct Store: Sendable {
    public let folder: URL

    public init(_ folder: URL = .applicationSupportDirectory.appending(path: "Friday")) { self.folder = folder }

    public var lastSent: URL { folder.appending(path: "last-sent-to-ai.txt") }

    func read<T: Decodable>(_ type: T.Type, _ name: String) throws -> T? {
        let file = folder.appending(path: name)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try JSONDecoder().decode(type, from: Data(contentsOf: file))
    }

    func write(_ value: some Encodable, _ name: String) throws {
        try save(JSONEncoder().encode(value), folder.appending(path: name))
    }

    func save(_ data: Data, _ file: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    public func tasks() throws -> SavedTasks { try read(SavedTasks.self, "tasks.json") ?? SavedTasks() }
    public func save(_ tasks: SavedTasks) throws { try write(tasks, "tasks.json") }

    public func recipes() throws -> Recipes { try read(Recipes.self, "recipes.json") ?? Recipes() }
    public func save(_ recipes: Recipes) throws { try write(recipes, "recipes.json") }

    public func history() -> [Entry] { ((try? read([Entry].self, "history.json")) ?? nil) ?? [] }
    public func save(_ history: [Entry]) throws { try write(history, "history.json") }

    public func spending() -> [Spent] { ((try? read([Spent].self, "spending.json")) ?? nil) ?? [] }
    public func save(_ spending: [Spent]) throws { try write(spending, "spending.json") }
}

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

    public init(said: String, app: String, ending: Ending, words: String, seconds: Double, usedAI: Bool) {
        (self.said, self.app, self.ending, self.words, self.seconds, self.usedAI) = (said, app, ending, words, seconds, usedAI)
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
