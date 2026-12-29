/// Trying again until something is settled or time is up.
struct Patience: Sendable {
    enum Try<Result> {
        case settled(Result)
        /// Not settled yet. If time runs out, this is the result.
        case notYet(Result)
    }

    var limit: Duration
    var pause: Duration

    /// Always tries at least once, and once more when time is up.
    func keepTrying<Result>(
        in app: some TargetApp, _ attempt: () async throws -> Try<Result>
    ) async throws -> Result {
        let start = app.now
        while true {
            try Task.checkCancellation()
            switch try await attempt() {
            case .settled(let result): return result
            case .notYet(let result):
                let left = limit - (app.now - start)
                guard left > .zero else { return result }
                try await app.wait(min(pause, left))
            }
        }
    }
}

/// The screen, or why it can't be used. An empty screen can't: the app is probably still loading.
enum Look: Equatable {
    case screen(Screen)
    case unreadable(String)
}

extension TargetApp {
    func carefulLook() async throws -> Look {
        do {
            let screen = try await look()
            return screen.items.isEmpty ? .unreadable("the screen is empty, so I can't tell") : .screen(screen)
        } catch let stop as CancellationError {
            throw stop
        } catch {
            return .unreadable("I couldn't read the screen: \(error)")
        }
    }
}
