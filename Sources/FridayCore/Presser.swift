/// Finds a thing by its name and presses it, once.
public struct Presser: Sendable {
    public enum Outcome: Equatable, Sendable {
        /// The press was made. Whether it worked is for the checker to say.
        case pressed
        /// The screen was read, and it isn't there. Nothing was pressed.
        case notThere(String)
        /// It wasn't safe to go on, or the press went wrong.
        case stopped(String, mayHaveHappened: Bool)
    }

    public var limit: Duration
    public var pause: Duration

    /// `limit` is how long to wait for the thing to show up. `pause` is the time between two looks.
    public init(limit: Duration = .seconds(5), pause: Duration = .milliseconds(200)) {
        self.limit = limit
        self.pause = pause
    }

    /// Presses only if exactly one thing has this kind and name. Never presses twice.
    public func press(_ target: Target, in app: some TargetApp) async throws -> Outcome {
        let start = app.now
        while true {
            try Task.checkCancellation()
            let notYet: Outcome
            switch try await find(target, in: app) {
            case .one(let id): return try await press(id, target, in: app)
            case .unclear(let why): return .stopped(why, mayHaveHappened: false)
            case .none(let why): notYet = .notThere(why)
            case .unreadable(let why): notYet = .stopped(why, mayHaveHappened: false)
            }
            let left = limit - (app.now - start)
            guard left > .zero else { return notYet }
            try await app.wait(min(pause, left))
        }
    }

    private enum Found {
        case one(id: Int)
        case unclear(String)
        case none(String)
        case unreadable(String)
    }

    private func find(_ target: Target, in app: some TargetApp) async throws -> Found {
        let screen: Screen
        do {
            screen = try await app.look()
        } catch let stop as CancellationError {
            throw stop
        } catch {
            return .unreadable("I couldn't read the screen: \(error)")
        }
        guard !screen.items.isEmpty else { return .unreadable("the screen is empty, so I can't tell") }

        let sameKind = screen.items.filter { $0.kind == target.kind }
        let matches = sameKind.enumerated().filter { sameName($0.element.name, target.name) }
        if matches.count > 1 {
            let places = matches.map { "\(target.kind.rawValue) \($0.offset + 1)" }.joined(separator: " and ")
            return .unclear("\(matches.count) things match \(target): \(places), counting from the top")
        }
        if let match = matches.first {
            guard let id = match.element.id else { return .unclear("\(target) can't be pressed") }
            return .one(id: id)
        }
        let close = sameKind.filter { mightBe($0.name, target.name) }.prefix(5)
        guard !close.isEmpty else { return .none("I don't see \(target)") }
        return .none("I don't see \(target), only \(close.map { quoted($0.name) }.joined(separator: ", "))")
    }

    private func press(_ id: Int, _ target: Target, in app: some TargetApp) async throws -> Outcome {
        do {
            try await app.press(id)
            return .pressed
        } catch let stop as CancellationError {
            throw stop
        } catch {
            return .stopped("pressing \(target) went wrong: \(error)", mayHaveHappened: true)
        }
    }
}
