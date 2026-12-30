import Brains
import FridayCore
import FridayUI

/// The brains you can pick from, and how each is reached.
enum BrainChoice {
    static let usual = "claude"

    static func all() -> [Service] {
        func one(_ id: String, _ name: String, _ about: String, _ company: String, _ models: [Service.Model]) -> Service {
            var service = Service(id: id, name: name, about: about, job: .brain,
                sends: "Your words and the names of an app's own buttons go to \(company). When an app's buttons have no names, and Screen Recording is on, one picture of its window goes too, with private things covered. If you ask about your screen, one picture of the window in front goes, with everything in it.",
                needsKey: true, hasKey: KeyStore.has(id))
            service.models = models
            return service
        }
        let claude = BrainModel.claude.map { Service.Model(id: $0.id, name: $0.name, about: $0.about) }
        func usual(_ company: ChatAPI.Company) -> [Service.Model] { [.init(id: company.model, name: company.model, about: "The usual one")] }
        return [
            one("claude", "Claude", "With your own key", "Anthropic", claude),
            one("openai", "OpenAI", "With your own key", "OpenAI", usual(.openAI)),
            one("google", "Google Gemini", "With your own key", "Google", usual(.google)),
            one("openrouter", "OpenRouter", "Hundreds of models, with your own key", "OpenRouter, and from there to the maker of the model", usual(.openRouter)),
        ]
    }

    static func make(_ id: String, model: String? = nil) async throws -> any Brain {
        guard let key = KeyStore.read(id) else { throw NoKey() }
        if let company = ChatAPI.Company(rawValue: id) { return ChatAPI(company, key: key, model: model) }
        return ClaudeAPI(key: key, model: model)
    }
}

struct NoKey: Error, CustomStringConvertible {
    let description = "I need a key for the brain first. Open Friday, then Brain and keys"
}
