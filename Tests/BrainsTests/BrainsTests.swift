import Foundation
import Testing

@testable import Brains

private func trouble(_ work: () throws -> Void) -> String {
    do { try work() } catch { return "\(error)" }
    return "no trouble"
}

@Test func theAPIRequestIsShapedAsTheDocsSay() throws {
    let request = try ClaudeAPI(key: "test-key").request(system: "SYS", prompt: "ASK")
    #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
    #expect(request.value(forHTTPHeaderField: "x-api-key") == "test-key")
    #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
    let data = try #require(request.httpBody)
    let body = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(body["model"] as? String == "claude-opus-5-6")
    #expect(body["fallbacks"] as? String == "default")
    #expect((body["output_config"] as? [String: String]) == ["effort": "low"])
    let message = try #require((body["messages"] as? [[String: Any]])?.first)
    #expect(message["role"] as? String == "user" && message["content"] as? [[String: String]] == [["type": "text", "text": "ASK"]])
    #expect(Set(body.keys) == ["model", "max_tokens", "system", "messages", "output_config", "fallbacks"])
}

private func api(_ stop: String) -> Data {
    Data(#"{"content":[{"type":"thinking","thinking":""},{"type":"text","text":"hi"}],"stop_reason":"\#(stop)","usage":{"input_tokens":5,"output_tokens":2}}"#.utf8)
}

@Test func onlyAWholeAnswerFromTheAPICounts() throws {
    #expect(try ClaudeAPI.read(api("end_turn"), status: 200) == .init(text: "hi", tokensIn: 5, tokensOut: 2))
    #expect(trouble { _ = try ClaudeAPI.read(api("max_tokens"), status: 200) } == "Claude's answer was cut off")
    #expect(trouble { _ = try ClaudeAPI.read(api("refusal"), status: 200) } == "Claude declined this request")
    #expect(trouble { _ = try ClaudeAPI.read(Data(), status: 401) } == "Claude didn't accept the API key")
    #expect(trouble { _ = try ClaudeAPI.read(Data(#"{"error":{"type":"x","message":"busy"}}"#.utf8), status: 529) }.contains("busy"))
}

@Test func anotherModelCanBePicked() throws {
    func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
    let fable = try ClaudeAPI(key: "k", model: "claude-fable-5-2").request(system: "S", prompt: "P")
    #expect(try body(fable)["model"] as? String == "claude-fable-5-2" && body(fable)["fallbacks"] as? String == "default")
    let haiku = try ClaudeAPI(key: "k", model: "claude-haiku-5-5").request(system: "S", prompt: "P")
    #expect(try body(haiku)["fallbacks"] == nil && haiku.value(forHTTPHeaderField: "anthropic-beta") == nil)
    #expect(try body(ChatAPI(.google, key: "k", model: "other").request(system: "S", prompt: "P"))["model"] as? String == "other")
    #expect(BrainModel.claude[0].id == plannerModel)
}
