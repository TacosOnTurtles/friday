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
    #expect((body["messages"] as? [[String: String]]) == [["role": "user", "content": "ASK"]])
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

private func code(_ stop: String, error: Bool = false) -> Data {
    Data(#"{"is_error":\#(error),"result":"hi","stop_reason":"\#(stop)","total_cost_usd":0.01,"usage":{"input_tokens":2,"cache_creation_input_tokens":600,"cache_read_input_tokens":0,"output_tokens":4}}"#.utf8)
}

@Test func onlyAWholeAnswerFromClaudeCodeCounts() throws {
    #expect(try ClaudeCode.read(code("end_turn")) == .init(text: "hi", tokensIn: 602, tokensOut: 4, dollars: 0.01))
    #expect(trouble { _ = try ClaudeCode.read(code("max_tokens")) } == "Claude's answer was cut off")
    #expect(trouble { _ = try ClaudeCode.read(code("end_turn", error: true)) } == "Claude Code said: hi")
    #expect(trouble { _ = try ClaudeCode.read(Data("oops".utf8)) } == "I couldn't read Claude Code's answer")
}

@Test func claudeCodeGetsNoToolsAndNoneOfYourThings() {
    let arguments = ClaudeCode.arguments(system: "SYS")
    #expect(arguments.contains("--safe-mode"))
    #expect(arguments.firstIndex(of: "--tools").map { arguments[$0 + 1] } == "")
    #expect(arguments.contains("--no-session-persistence"))
}
