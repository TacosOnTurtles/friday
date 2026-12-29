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
    /// With a `place`, it also stops if that title is no longer the one that's open.
    public func press(_ target: Target, place: String? = nil, in app: some TargetApp) async throws -> Outcome {
        let found: Found = try await Patience(limit: limit, pause: pause).keepTrying(in: app) {
            let screen: Screen
            switch try await app.carefulLook() {
            case .screen(let seen): screen = seen
            case .unreadable(let why): return .notYet(.no(.stopped(why, mayHaveHappened: false)))
            }
            if let place, let why = screen.isNotAt(place) {
                return .settled(.no(.stopped(why, mayHaveHappened: false)))
            }
            switch screen.find(target) {
            case .one(let item):
                guard let id = item.id else {
                    return .settled(.no(.stopped("\(target) can't be pressed", mayHaveHappened: false)))
                }
                return .settled(.yes(id: id))
            case .many(let why): return .settled(.no(.stopped(why, mayHaveHappened: false)))
            case .none(let why): return .notYet(.no(.notThere(why)))
            }
        }
        switch found {
        case .yes(let id): return try await press(id, target, in: app)
        case .no(let outcome): return outcome
        }
    }

    private enum Found {
        case yes(id: Int)
        case no(Outcome)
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
