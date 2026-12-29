import Foundation
import FridayCore

/// Voices from other companies, with your own key. What Friday says is sent to them, and comes back as a sound file.
public enum VoiceAPI {
    public struct Voice: Codable, Equatable, Sendable {
        public let id: String, name: String, about: String
    }

    // MARK: ElevenLabs

    public static func elevenLabs(_ text: String, voice: String, speed: Double, key: String) async throws -> Data {
        let (data, status) = try await Web.send(try elevenRequest(text, voice: voice, speed: speed, key: key), to: "ElevenLabs")
        guard status == 200 else { throw Web.trouble(data, status: status, from: "ElevenLabs") }
        return data
    }

    static func elevenRequest(_ text: String, voice: String, speed: Double, key: String) throws -> URLRequest {
        struct Settings: Encodable { let speed: Double }
        struct Body: Encodable { let text: String, model_id: String, voice_settings: Settings }
        guard !voice.isEmpty, voice.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { throw BrainTrouble("That isn't an ElevenLabs voice") }
        var request = URLRequest(url: URL(string: "https://api.elevenlabs.io/v1/text-to-speech/\(voice)?output_format=mp3_44100_128")!, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue(key, forHTTPHeaderField: "xi-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // They allow 0.7 to 1.2.
        request.httpBody = try JSONEncoder().encode(Body(text: text, model_id: "eleven_multilingual_v2", voice_settings: .init(speed: min(1.2, max(0.7, speed)))))
        return request
    }

    public static func elevenVoices(key: String) async throws -> [Voice] {
        var request = URLRequest(url: URL(string: "https://api.elevenlabs.io/v2/voices?page_size=30")!, timeoutInterval: 20)
        request.setValue(key, forHTTPHeaderField: "xi-api-key")
        let (data, status) = try await Web.send(request, to: "ElevenLabs")
        guard status == 200 else { throw Web.trouble(data, status: status, from: "ElevenLabs") }
        return try readVoices(data)
    }

    static func readVoices(_ data: Data) throws -> [Voice] {
        struct One: Decodable { let voice_id: String, name: String?, labels: [String: String]? }
        struct Reply: Decodable { let voices: [One] }
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data) else { throw BrainTrouble("I couldn't read ElevenLabs' voices") }
        return reply.voices.map { one in
            // "Rachel - calm and warm" is a name and a description.
            let name = (one.name ?? "Voice").split(separator: " - ", maxSplits: 1).first.map(String.init) ?? "Voice"
            return Voice(id: one.voice_id, name: name, about: [one.labels?["descriptive"] ?? one.labels?["description"], one.labels?["accent"]].compactMap { $0?.capitalized }.joined(separator: ", "))
        }
    }

    // MARK: Hugging Face

    /// Kokoro on a server, through Hugging Face.
    public static func huggingFace(_ text: String, voice: String, speed: Double, key: String) async throws -> Data {
        let (data, status) = try await Web.send(try huggingRequest(text, voice: voice, speed: speed, key: key), to: "Hugging Face")
        guard status == 200 else { throw Web.trouble(data, status: status, from: "Hugging Face") }
        struct Reply: Decodable { struct Audio: Decodable { let url: URL }; let audio: Audio }
        guard let file = try? JSONDecoder().decode(Reply.self, from: data).audio.url, file.scheme == "https" else { throw BrainTrouble("I couldn't read Hugging Face's answer") }
        // The file is fetched without your key.
        let (sound, got) = try await Web.send(URLRequest(url: file, timeoutInterval: 20), to: "Hugging Face")
        guard got == 200 else { throw Web.trouble(sound, status: got, from: "Hugging Face") }
        return sound
    }

    static func huggingRequest(_ text: String, voice: String, speed: Double, key: String) throws -> URLRequest {
        struct Body: Encodable { let text: String, voice: String, speed: Double }
        var request = URLRequest(url: URL(string: "https://router.huggingface.co/fal-ai/fal-ai/kokoro/american-english")!, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Body(text: text, voice: voice, speed: speed))
        return request
    }
}

/// Asks a company whether a key works, without sending anything of yours.
public enum KeyCheck {
    public static func works(_ service: String, called name: String, key: String) async throws {
        guard let request = request(service, key: key) else { return }
        let (data, status) = try await Web.send(request, to: name)
        guard status == 200 else { throw Web.trouble(data, status: status, from: name) }
    }

    static func request(_ service: String, key: String) -> URLRequest? {
        let (url, header, value): (String, String, String)
        switch service {
        case "claude": (url, header, value) = ("https://api.anthropic.com/v1/models?limit=1", "x-api-key", key)
        case "openai": (url, header, value) = ("https://api.openai.com/v1/models", "Authorization", "Bearer \(key)")
        case "google": (url, header, value) = ("https://generativelanguage.googleapis.com/v1beta/openai/models", "Authorization", "Bearer \(key)")
        // Its list of models is open to all, so ask about the key itself.
        case "openrouter": (url, header, value) = ("https://openrouter.ai/api/v1/key", "Authorization", "Bearer \(key)")
        case "elevenLabs": (url, header, value) = ("https://api.elevenlabs.io/v2/voices?page_size=1", "xi-api-key", key)
        case "huggingFace": (url, header, value) = ("https://huggingface.co/api/whoami-v2", "Authorization", "Bearer \(key)")
        default: return nil
        }
        var request = URLRequest(url: URL(string: url)!, timeoutInterval: 20)
        request.setValue(value, forHTTPHeaderField: header)
        if service == "claude" { request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version") }
        return request
    }
}
