/// Types into a field, once, and proves that the words are there.
public struct Typer: Sendable {
    public enum Outcome: Equatable, Sendable {
        /// The field was read back and holds exactly the text.
        case typed
        case stopped(String, mayHaveHappened: Bool)
    }

    public var limit: Duration
    public var pause: Duration

    public init(limit: Duration = .seconds(5), pause: Duration = .milliseconds(200)) {
        self.limit = limit
        self.pause = pause
    }

    /// Types only if the right place is open and the field is empty, so it never
    /// writes in another chat or adds to something you had started.
    /// `place` is the title the plan last proved was open.
    public func type(
        _ text: String, field: String, place: String?, in app: some TargetApp
    ) async throws -> Outcome {
        let target = Target(.field, field)
        let ready: Ready = try await Patience(limit: limit, pause: pause).keepTrying(in: app) {
            let screen: Screen
            switch try await app.carefulLook() {
            case .screen(let seen): screen = seen
            case .unreadable(let why): return .notYet(.no(why))
            }
            if let why = screen.isNotAt(place) { return .settled(.no(why)) }
            switch screen.find(target) {
            case .many(let why): return .settled(.no(why))
            case .none(let why): return .notYet(.no(why))
            case .one(let item):
                guard let id = item.id else { return .settled(.no("\(target) can't be typed in")) }
                guard let value = item.value else {
                    return .settled(.no("I can't read what is in \(target), so I couldn't prove what I typed"))
                }
                guard value.isEmpty else { return .settled(.no("\(target) already says \(quoted(value))")) }
                return .settled(.yes(id: id))
            }
        }
        switch ready {
        case .no(let why): return .stopped(why, mayHaveHappened: false)
        case .yes(let id): return try await type(text, id, target, place, in: app)
        }
    }

    private enum Ready {
        case yes(id: Int)
        case no(String)
    }

    private func type(
        _ text: String, _ id: Int, _ target: Target, _ place: String?, in app: some TargetApp
    ) async throws -> Outcome {
        do {
            try await app.type(text, into: id)
        } catch let stop as CancellationError {
            throw stop
        } catch {
            return .stopped("typing in \(target) went wrong: \(error)", mayHaveHappened: !(error is NothingDone))
        }
        // The place is read together with the words: the right words in the wrong chat are no proof.
        let problem: String? = try await Patience(limit: limit, pause: pause).keepTrying(in: app) {
            switch try await app.carefulLook() {
            case .unreadable(let why): return .notYet(why)
            case .screen(let screen):
                if let why = screen.isNotAt(place) { return .settled(why) }
                switch screen.answer(.see(target, value: text)) {
                case .yes: return .settled(nil)
                case .no(let why): return .notYet(why)
                }
            }
        }
        return problem.map { .stopped($0, mayHaveHappened: true) } ?? .typed
    }
}
