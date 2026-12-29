import Foundation
import Testing

@testable import Brains

private func trouble(_ work: () throws -> Void) -> String {
    do { try work() } catch { return "\(error)" }
    return "no trouble"
}

private func body(_ request: URLRequest) throws -> [String: Any] {
    let data = try #require(request.httpBody)
    return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

@Test(arguments: ChatAPI.Company.allCases) func otherBrainsGetTheSameWordsAndTheirOwnKey(_ company: ChatAPI.Company) throws {
    let request = try ChatAPI(company, key: "test-key").request(system: "SYS", prompt: "ASK", picture: Data([1, 2, 3]))
    #expect(request.url?.scheme == "https" && request.url?.path.hasSuffix("/chat/completions") == true)
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
    let body = try body(request)
    #expect(body["model"] as? String == company.model)
    let messages = try #require(body["messages"] as? [[String: Any]])
    #expect(messages.map { $0["role"] as? String } == ["system", "user"])
    let parts = try #require(messages[1]["content"] as? [[String: Any]])
    #expect(parts[0]["text"] as? String == "ASK")
    #expect((parts[1]["image_url"] as? [String: String])?["url"] == "data:image/png;base64,AQID")
}

private func chat(_ finish: String, refusal: String = "null") -> Data {
    Data(#"{"choices":[{"message":{"content":"hi","refusal":\#(refusal)},"finish_reason":"\#(finish)"}],"usage":{"prompt_tokens":5,"completion_tokens":2}}"#.utf8)
}

@Test func onlyAWholeAnswerFromAnotherBrainCounts() throws {
    #expect(try ChatAPI.read(chat("stop"), status: 200, from: .openAI) == .init(text: "hi", tokensIn: 5, tokensOut: 2))
    #expect(trouble { _ = try ChatAPI.read(chat("length"), status: 200, from: .google) } == "Google's answer was cut off")
    #expect(trouble { _ = try ChatAPI.read(chat("stop", refusal: #""no""#), status: 200, from: .openAI) } == "OpenAI declined this request")
    #expect(trouble { _ = try ChatAPI.read(Data(), status: 401, from: .openAI) } == "OpenAI didn't accept the key")
    // Google wraps its errors in a list.
    #expect(trouble { _ = try ChatAPI.read(Data(#"[{"error":{"code":400,"message":"bad"}}]"#.utf8), status: 400, from: .google) }.contains("bad"))
}

@Test func voiceServicesGetOnlyTheWords() throws {
    let eleven = try VoiceAPI.elevenRequest("Hello", voice: "abc123", speed: 3, key: "k")
    #expect(eleven.url?.absoluteString == "https://api.elevenlabs.io/v1/text-to-speech/abc123?output_format=mp3_44100_128")
    #expect(eleven.value(forHTTPHeaderField: "xi-api-key") == "k")
    #expect(try body(eleven)["text"] as? String == "Hello")
    #expect((try body(eleven)["voice_settings"] as? [String: Double])?["speed"] == 1.2)
    #expect(trouble { _ = try VoiceAPI.elevenRequest("Hello", voice: "../user", speed: 1, key: "k") } != "no trouble")
    #expect(Set(try body(try VoiceAPI.huggingRequest("Hello", voice: "af_heart", speed: 1, key: "k")).keys) == ["text", "voice", "speed"])
    let voices = try VoiceAPI.readVoices(Data(#"{"voices":[{"voice_id":"a1","name":"Rachel - calm","labels":{"accent":"american","descriptive":"calm"}}]}"#.utf8))
    #expect(voices == [.init(id: "a1", name: "Rachel", about: "Calm, American")])
}

@Test func aKeyIsCheckedWithoutSendingAnything() {
    for service in ["claude", "openai", "google", "openrouter", "elevenLabs", "huggingFace"] {
        let request = KeyCheck.request(service, key: "secret")
        #expect(request?.httpMethod == "GET" && request?.httpBody == nil && request?.url?.absoluteString.contains("secret") == false)
    }
    #expect(trouble { try KeyStore.save("two words", for: "test") } == "That doesn't look like a key")
    #expect(trouble { try KeyStore.save("", for: "test") } == "That doesn't look like a key")
}
