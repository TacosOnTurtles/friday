import Foundation
import FridayCore

/// OpenAI, Google and OpenRouter, with your own key. All three take the same kind of request.
public struct ChatAPI: Brain {
    public enum Company: String, CaseIterable, Sendable {
        case openAI = "openai", google, openRouter = "openrouter"

        public var name: String {
            switch self {
            case .openAI: "OpenAI"
            case .google: "Google"
            case .openRouter: "OpenRouter"
            }
        }

        var url: String {
            switch self {
            case .openAI: "https://api.openai.com/v1"
            case .google: "https://generativelanguage.googleapis.com/v1beta/openai"
            case .openRouter: "https://openrouter.ai/api/v1"
            }
        }

        /// Looked up in December 2026.
        public var model: String {
            switch self {
            case .openAI: "gpt-6.2-sol"
            case .google: "gemini-helium"
            case .openRouter: "anthropic/claude-opus-5.6"
            }
        }

        /// Dollars for a million tokens in and out, in December 2026.
        var price: (Double, Double)? {
            switch self {
            case .openAI: (2, 10)
            case .google: (1.5, 7.5)
            case .openRouter: nil
            }
        }
    }

    public let company: Company
    public var name: String { "\(company.name), your own key" }
    private let key: String

    let model: String

    public init(_ company: Company, key: String, model: String? = nil) { (self.company, self.key, self.model) = (company, key, model ?? company.model) }

    public func answer(system: String, prompt: String) async throws -> BrainAnswer { try await answer(system, prompt, nil) }
    public func answer(system: String, prompt: String, picture: Data) async throws -> BrainAnswer { try await answer(system, prompt, picture) }

    private func answer(_ system: String, _ prompt: String, _ picture: Data?) async throws -> BrainAnswer {
        let (data, status) = try await Web.send(try request(system: system, prompt: prompt, picture: picture), to: company.name)
        var answer = try Self.read(data, status: status, from: company)
        // OpenRouter says what it cost. For the others it is worked out.
        if answer.dollars == nil, model == company.model, let price = company.price { answer.dollars = (Double(answer.tokensIn) * price.0 + Double(answer.tokensOut) * price.1) / 1e6 }
        return answer
    }

    func request(system: String, prompt: String, picture: Data? = nil) throws -> URLRequest {
        struct Body: Encodable {
            struct Picture: Encodable { let url: String }
            struct Part: Encodable { let type: String; var text: String?; var image_url: Picture? }
            struct Message: Encodable { let role: String, content: [Part] }
            let model: String, messages: [Message], max_completion_tokens: Int, reasoning_effort: String
        }
        let parts = [Body.Part(type: "text", text: prompt)] + (picture.map { [Body.Part(type: "image_url", image_url: .init(url: "data:image/png;base64,\($0.base64EncodedString())"))] } ?? [])
        var request = URLRequest(url: URL(string: company.url + "/chat/completions")!, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Body(
            model: model, messages: [.init(role: "system", content: [.init(type: "text", text: system)]), .init(role: "user", content: parts)],
            max_completion_tokens: 8192, reasoning_effort: "low"))
        return request
    }

    static func read(_ data: Data, status: Int, from company: Company) throws -> BrainAnswer {
        struct Reply: Decodable {
            struct Message: Decodable { let content: String?, refusal: String? }
            struct Choice: Decodable { let message: Message, finish_reason: String? }
            struct Usage: Decodable { let prompt_tokens: Int?, completion_tokens: Int?, cost: Double? }
            let choices: [Choice], usage: Usage?
        }
        guard status == 200 else { throw Web.trouble(data, status: status, from: company.name) }
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data), let first = reply.choices.first else { throw BrainTrouble("I couldn't read \(company.name)'s answer") }
        guard first.message.refusal == nil, first.finish_reason != "content_filter" else { throw BrainTrouble("\(company.name) declined this request") }
        // Anything but a normal end is no whole plan.
        guard first.finish_reason == "stop", let text = first.message.content, !text.isEmpty else { throw BrainTrouble("\(company.name)'s answer was cut off") }
        return BrainAnswer(text: text, tokensIn: reply.usage?.prompt_tokens ?? 0, tokensOut: reply.usage?.completion_tokens ?? 0, dollars: reply.usage?.cost)
    }
}

/// One place for sending. Nothing is kept on disk, and an error never shows your key.
enum Web {
    static func send(_ request: URLRequest, to name: String) async throws -> (Data, Int) {
        do {
            let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch let stop as CancellationError { throw stop } catch {
            try Task.checkCancellation()
            throw BrainTrouble("I couldn't reach \(name): \(error.localizedDescription)")
        }
    }

    static func trouble(_ data: Data, status: Int, from name: String) -> BrainTrouble {
        switch status {
        case 401, 403: return BrainTrouble("\(name) didn't accept the key")
        case 402: return BrainTrouble("There is no credit left at \(name)")
        case 429: return BrainTrouble("\(name) says it's too much right now, or your credit is used up")
        default: break
        }
        // Each company puts its reason somewhere else.
        var why = "no reason given"
        let json = try? JSONSerialization.jsonObject(with: data)
        let top = (json as? [String: Any]) ?? (json as? [[String: Any]])?.first
        if let error = top?["error"] as? [String: Any], let text = error["message"] as? String { why = text }
        else if let text = top?["error"] as? String { why = text }
        else if let detail = top?["detail"] as? [String: Any], let text = detail["message"] as? String { why = text }
        return BrainTrouble("\(name) gave an error (\(status)): \(why.prefix(200))")
    }
}
