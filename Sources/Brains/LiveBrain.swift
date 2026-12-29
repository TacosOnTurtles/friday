import Foundation
import FridayCore

/// Writes the next step over a connection that stays open for the whole task. It gets the same words
/// as any other brain: no sound, and no picture of the screen.
public actor LiveBrain: LiveSteps {
    public nonisolated let name: String
    private let wire: LiveWire, key: String, address: URL?
    private var line: LiveLine?
    /// An answer is here, but the end of its turn isn't yet.
    private var isOwed = false
    private var used = LiveUse()

    public init(_ company: LiveCompany, key: String, model: String? = nil) { self.init(company, key: key, model: model, address: nil) }

    init(_ company: LiveCompany, key: String, model: String? = nil, address: URL?) {
        (wire, self.key, self.address) = (LiveWire(company: company, model: model ?? company.models[0].id), key, address)
        name = "\(company.name) live"
    }

    static let pace = "\n\nYou are on a connection that stays open, so you are asked again right after your steps. Answer at once, without thinking aloud. Give only the next one or two steps, then look."

    public func answer(system: String, prompt: String) async throws -> BrainAnswer {
        let line = try await opened(system)
        do {
            let text = try await line.within(20) { try await self.exchange(prompt, on: line) }
            return counted(text)
        } catch {
            line.close()
            self.line = nil
            throw error
        }
    }

    /// Ends the connection. Returns what was used and not counted yet.
    public func close() async -> BrainAnswer? {
        guard let line else { return nil }
        if isOwed { try? await line.within(1.5) { try await self.settle(line) } }
        line.close()
        self.line = nil
        return used == LiveUse() ? nil : counted("")
    }

    private func opened(_ system: String) async throws -> LiveLine {
        if let line { return line }
        let new = LiveLine(wire, key: key, address: address)
        do { try await new.open(wire.helloToWrite(system + Self.pace)) } catch {
            new.close()
            throw error
        }
        (line, isOwed) = (new, false)
        return new
    }

    private func exchange(_ prompt: String, on line: LiveLine) async throws -> String {
        // What is left of the last turn must not be taken for this one.
        try await settle(line)
        for message in wire.ask(prompt) { try await line.send(message) }
        isOwed = true
        var text: String?
        while true {
            for event in try await line.next() {
                switch event {
                case .text(let words): text = words
                case .call(let id, let name): for message in wire.result("ok", of: id, name, quietly: true) { try await line.send(message) }
                case .used(let more): used = used + more
                case .finished: isOwed = false
                case .trouble(let why): throw BrainTrouble("\(wire.company.name) gave an error: \(why.prefix(200))")
                case .ready, .sound, .saying, .heard, .youBegan: break
                }
            }
            if let text { return text }
            if !isOwed { throw BrainTrouble("\(wire.company.name) gave no whole answer") }
        }
    }

    private func settle(_ line: LiveLine) async throws {
        while isOwed {
            for event in try await line.next() {
                if case .used(let more) = event { used = used + more }
                if case .finished = event { isOwed = false }
            }
        }
    }

    private func counted(_ text: String) -> BrainAnswer {
        defer { used = LiveUse() }
        return BrainAnswer(text: text, tokensIn: used.tokensIn, tokensOut: used.tokensOut, dollars: used.dollars(wire.model))
    }
}
