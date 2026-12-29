import Foundation
import Synchronization

/// How a task was done. Friday takes the first one that fits.
public enum Approach: String, Codable, Equatable, Sendable {
    /// It did this before, so no AI was asked.
    case memory
    /// The AI wrote the whole plan once.
    case once
    /// The AI was asked again after each few steps.
    case steps
    /// The same, over a connection that stays open.
    case live
}

/// A brain with a connection that stays open during one task.
public protocol LiveSteps: Brain {
    /// Returns what was used and not counted yet.
    func close() async -> BrainAnswer?
}

/// Asks the live brain first. When it fails or answers nonsense, the usual brain takes over for the rest
/// of the task. It can: every request says what was done so far. Neither can do anything itself.
public final class LiveFirst: Brain {
    public let name: String
    private let live: any LiveSteps
    private let backup: @Sendable () async throws -> any Brain
    private let answered: @Sendable (String, BrainAnswer) -> Void
    private let took: @Sendable (Approach) -> Void
    private let why = Mutex<String?>(nil)

    public init(
        _ live: any LiveSteps, backup: @escaping @Sendable () async throws -> any Brain, answered: @escaping @Sendable (String, BrainAnswer) -> Void = { _, _ in },
        took: @escaping @Sendable (Approach) -> Void = { _ in }
    ) { (name, self.live, self.backup, self.answered, self.took) = (live.name, live, backup, answered, took) }

    /// Why it gave up on the live brain, if it did.
    public var trouble: String? { why.withLock { $0 } }

    public func answer(system: String, prompt: String) async throws -> BrainAnswer {
        if trouble == nil {
            do {
                let answer = try await live.answer(system: system, prompt: prompt)
                answered(live.name, answer)
                _ = try Planner.read(answer.text, mayLook: true)
                took(.live)
                return answer
            } catch {
                // You stopped it. That is no reason to ask somebody else.
                try Task.checkCancellation()
                why.withLock { $0 = "\(error)" }
                await close()
            }
        }
        return try await other { try await $0.answer(system: system, prompt: prompt) }
    }

    /// A picture goes to the usual brain, because not every live model takes one.
    public func answer(system: String, prompt: String, picture: Data) async throws -> BrainAnswer {
        try await other { try await $0.answer(system: system, prompt: prompt, picture: picture) }
    }

    public func close() async { if let rest = await live.close() { answered(live.name, rest) } }

    private func other(_ ask: (any Brain) async throws -> BrainAnswer) async throws -> BrainAnswer {
        let brain = try await backup(), answer = try await ask(brain)
        answered(brain.name, answer)
        took(.steps)
        return answer
    }
}
