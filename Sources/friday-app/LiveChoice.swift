import Brains
import FridayCore
import FridayUI

/// The live connections you can pick from.
enum LiveChoice {
    /// "live-openai" uses the same key as "openai".
    static func keyName(_ id: String) -> String { id.hasPrefix("live-") ? String(id.dropFirst(5)) : id }

    static func all() -> [Service] {
        [Service(id: "off", name: "None", about: "The brain above is asked again after every few steps", job: .live, sends: "Nothing more than before.", needsKey: false, hasKey: false)]
            + LiveCompany.allCases.map { company in
                var service = Service(
                    id: "live-" + company.rawValue, name: "\(company.name) live", about: "One connection that stays open", job: .live,
                    sends: "In an app Friday doesn't know, your words and the names of the app's own buttons go to \(company.name). No picture of your screen. With live talk on, your voice goes there too.",
                    needsKey: true, hasKey: KeyStore.has(company.rawValue))
                service.models = company.models.map { .init(id: $0.id, name: $0.id, about: $0.about) }
                return service
            }
    }

    private static func picked(_ settings: Settings) -> (LiveCompany, String?)? {
        guard settings.live.hasPrefix("live-"), let company = LiveCompany(rawValue: keyName(settings.live)) else { return nil }
        return (company, settings.models[settings.live])
    }

    /// For the steps in an app nobody prepared. Without a key, there is simply none.
    static func steps(_ settings: Settings) -> (@Sendable () async throws -> (any LiveSteps)?)? {
        guard let (company, model) = picked(settings) else { return nil }
        return { KeyStore.read(company.rawValue).map { LiveBrain(company, key: $0, model: model) } }
    }

    @MainActor static func talk(_ settings: Settings) -> LiveConversation? {
        guard let (company, model) = picked(settings), let key = KeyStore.read(company.rawValue) else { return nil }
        return LiveConversation(company, key: key, model: model)
    }
}
