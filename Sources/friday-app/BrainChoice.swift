import Brains
import FridayCore
import FridayUI

/// The brains you can pick from, and how each is reached.
enum BrainChoice {
    static let usual = "claude"

    static func all() -> [Service] {
        func one(_ id: String, _ name: String, _ about: String, _ company: String) -> Service {
            Service(id: id, name: name, about: about, job: .brain,
                sends: "Your words and the names of an app's own buttons go to \(company). When an app's buttons have no names, and Screen Recording is on, one picture of its window goes too, with private things covered.",
                needsKey: true, hasKey: KeyStore.has(id))
        }
        return [
            one("claude", "Claude", "Claude Opus 5.6, with your own key", "Anthropic"),
            one("openai", "OpenAI", "\(ChatAPI.Company.openAI.model), with your own key", "OpenAI"),
            one("google", "Google Gemini", "\(ChatAPI.Company.google.model), with your own key", "Google"),
            one("openrouter", "OpenRouter", "Claude Opus 5.6 through OpenRouter, with your own key", "OpenRouter, and from there to Anthropic"),
        ]
    }

    static func make(_ id: String) async throws -> any Brain {
        guard let key = KeyStore.read(id) else { throw NoKey() }
        if let company = ChatAPI.Company(rawValue: id) { return ChatAPI(company, key: key) }
        return ClaudeAPI(key: key)
    }
}

struct NoKey: Error, CustomStringConvertible {
    let description = "I need a key for the brain first. Open Friday, then Brain and keys"
}
