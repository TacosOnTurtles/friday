import Foundation
import FridayCore

/// Claude with an API key you made yourself. Works on iPhone too.
public struct ClaudeAPI: Brain {
    public let name = "your own API key"
    private let key: String

    public init(key: String) { self.key = key }

    public func answer(system: String, prompt: String) async throws -> BrainAnswer { try await answer(system: system, prompt: prompt, image: nil) }
    public func answer(system: String, prompt: String, picture: Data) async throws -> BrainAnswer { try await answer(system: system, prompt: prompt, image: picture) }

    private func answer(system: String, prompt: String, image: Data?) async throws -> BrainAnswer {
        let (data, response): (Data, URLResponse)
        do {
            // Nothing is kept on disk.
            (data, response) = try await URLSession(configuration: .ephemeral).data(for: try request(system: system, prompt: prompt, picture: image))
        } catch let stop as CancellationError { throw stop } catch {
            throw BrainTrouble("I couldn't reach Claude: \(error.localizedDescription)")
        }
        var answer = try Self.read(data, status: (response as? HTTPURLResponse)?.statusCode ?? 0)
        // Claude Opus 5.6: $4 and $20 for a million tokens.
        answer.dollars = Double(answer.tokensIn) * 4e-6 + Double(answer.tokensOut) * 20e-6
        return answer
    }

    func request(system: String, prompt: String, picture: Data? = nil) throws -> URLRequest {
        struct Body: Encodable {
            struct Source: Encodable { var type = "base64", media_type = "image/png"; let data: String }
            struct Block: Encodable { let type: String; var text: String?; var source: Source? }
            struct Message: Encodable { let role: String, content: [Block] }
            struct Output: Encodable { let effort: String }
            let model: String, max_tokens: Int, system: String, messages: [Message], output_config: Output, fallbacks: String
        }
        let blocks = (picture.map { [Body.Block(type: "image", source: .init(data: $0.base64EncodedString()))] } ?? []) + [Body.Block(type: "text", text: prompt)]
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        // If the model wrongly declines, Claude's servers try another one in the same call.
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONEncoder().encode(Body(
            model: plannerModel, max_tokens: 4096, system: system, messages: [.init(role: "user", content: blocks)],
            output_config: .init(effort: "low"), fallbacks: "default"))
        return request
    }

    static func read(_ data: Data, status: Int) throws -> BrainAnswer {
        struct Reply: Decodable {
            struct Block: Decodable { let type: String, text: String? }
            struct Usage: Decodable { let input_tokens: Int, output_tokens: Int }
            let content: [Block], stop_reason: String?, usage: Usage
        }
        struct Failure: Decodable {
            struct Detail: Decodable { let message: String }
            let error: Detail
        }
        guard status == 200 else {
            if status == 401 { throw BrainTrouble("Claude didn't accept the API key") }
            let why = (try? JSONDecoder().decode(Failure.self, from: data))?.error.message ?? "no reason given"
            throw BrainTrouble("Claude gave an error (\(status)): \(why)")
        }
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data) else { throw BrainTrouble("I couldn't read Claude's answer") }
        // Anything but a normal end is no whole plan.
        guard reply.stop_reason == "end_turn" else {
            throw BrainTrouble(reply.stop_reason == "refusal" ? "Claude declined this request" : "Claude's answer was cut off")
        }
        return BrainAnswer(
            text: reply.content.filter { $0.type == "text" }.compactMap(\.text).joined(),
            tokensIn: reply.usage.input_tokens, tokensOut: reply.usage.output_tokens)
    }
}
