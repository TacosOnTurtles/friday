import Foundation

/// The companies with a live model: one connection that stays open, instead of a new request each time.
public enum LiveCompany: String, CaseIterable, Sendable {
    case openAI = "openai", google

    public var name: String { self == .openAI ? "OpenAI" : "Google" }

    /// Looked up in December 2026. The first one is the usual one.
    public var models: [(id: String, about: String)] {
        switch self {
        case .openAI: [("gpt-realtime-2.1", "The usual one"), ("gpt-realtime-2.1-mini", "Cheaper")]
        case .google: [("gemini-live-1", "The usual one"), ("gemini-4-live", "The one before")]
        }
    }

    /// Dollars for a million tokens in December 2026: words in and out, sound in and out, and what was sent before.
    static func price(_ model: String) -> (textIn: Double, textOut: Double, soundIn: Double, soundOut: Double, again: Double)? {
        switch model {
        case "gpt-realtime-2.1": (4, 24, 32, 64, 0.4)
        case "gpt-realtime-2.1-mini": (0.6, 2.4, 10, 20, 0.3)
        // What was sent before counts in full: Google charges less, so this is never too low.
        case "gemini-live-1", "gemini-4-live": (0.75, 4.5, 3, 12, 0.75)
        default: nil
        }
    }

    func request(model: String, key: String) -> URLRequest {
        var request: URLRequest
        switch self {
        case .openAI:
            request = URLRequest(url: URL(string: "wss://api.openai.com/v1/realtime")!.appending(queryItems: [.init(name: "model", value: model)]))
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        case .google:
            // In a header and never in the address, which can end up in logs.
            request = URLRequest(url: URL(string: "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent")!)
            request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        }
        request.timeoutInterval = 15
        return request
    }

    /// Samples a second it wants to hear. Both speak 24,000.
    public var hears: Double { self == .openAI ? 24000 : 16000 }
}

/// Something the live model may ask for. It has no details to fill in: Friday uses your own words.
public struct LiveTool: Equatable, Sendable {
    public let name: String, about: String
    public init(name: String, about: String) { (self.name, self.about) = (name, about) }
}

public struct LiveUse: Equatable, Sendable {
    var textIn = 0, soundIn = 0, again = 0, textOut = 0, soundOut = 0

    var tokensIn: Int { textIn + soundIn + again }
    var tokensOut: Int { textOut + soundOut }

    static func + (a: LiveUse, b: LiveUse) -> LiveUse {
        LiveUse(textIn: a.textIn + b.textIn, soundIn: a.soundIn + b.soundIn, again: a.again + b.again, textOut: a.textOut + b.textOut, soundOut: a.soundOut + b.soundOut)
    }

    func dollars(_ model: String) -> Double? {
        guard let price = LiveCompany.price(model) else { return nil }
        return (Double(textIn) * price.textIn + Double(soundIn) * price.soundIn + Double(again) * price.again + Double(textOut) * price.textOut + Double(soundOut) * price.soundOut) / 1e6
    }
}

/// What came in over the open connection, the same for every company.
public enum LiveEvent: Equatable, Sendable {
    case ready
    /// A whole written answer.
    case text(String)
    /// A piece of speech: 24,000 samples a second, 16 bits.
    case sound(Data)
    /// What it is saying, and what it heard you say. Both can come in pieces.
    case saying(String)
    case heard(String)
    /// You started to talk, so it must be quiet.
    case youBegan
    case call(id: String, name: String)
    case used(LiveUse)
    case finished
    case trouble(String)
}

/// Turns what Friday wants into each company's messages, and back.
struct LiveWire: Sendable {
    let company: LiveCompany, model: String

    /// Google's live models only speak. So the written answer comes as the text of this function.
    static let writes = "answer"

    // MARK: Out

    /// For written steps. Nothing is heard or said.
    func helloToWrite(_ system: String) -> String {
        switch company {
        case .openAI:
            json(["type": "session.update", "session": [
                "type": "realtime", "model": model, "output_modalities": ["text"], "instructions": system, "audio": ["input": ["turn_detection": NSNull()]],
            ]])
        case .google:
            json(["setup": [
                "model": "models/\(model)", "generationConfig": ["responseModalities": ["AUDIO"]],
                "systemInstruction": ["parts": [["text": system + "\n\nGive every answer by calling the function \(Self.writes) once, with your whole answer as its text. Say nothing aloud."]]],
                "tools": [["functionDeclarations": [[
                    "name": Self.writes, "description": "Gives your whole answer.", "behavior": "NON_BLOCKING",
                    "parameters": ["type": "OBJECT", "properties": ["text": ["type": "STRING"]], "required": ["text"]],
                ]]]],
                "contextWindowCompression": ["slidingWindow": [String: Any]()],
            ]])
        }
    }

    func helloToTalk(_ system: String, tools: [LiveTool]) -> String {
        switch company {
        case .openAI:
            let sound: [String: Any] = ["type": "audio/pcm", "rate": 24000]
            return json(["type": "session.update", "session": [
                "type": "realtime", "model": model, "output_modalities": ["audio"], "instructions": system,
                "audio": [
                    "input": ["format": sound, "transcription": ["model": "gpt-transcribe"], "turn_detection": ["type": "semantic_vad", "create_response": true, "interrupt_response": true]],
                    "output": ["format": sound, "voice": "marin"],
                ],
                "tools": tools.map { ["type": "function", "name": $0.name, "description": $0.about, "parameters": ["type": "object", "properties": [String: Any]()]] },
                "tool_choice": "auto",
            ]])
        case .google:
            return json(["setup": [
                "model": "models/\(model)", "generationConfig": ["responseModalities": ["AUDIO"], "speechConfig": ["voiceConfig": ["prebuiltVoiceConfig": ["voiceName": "Kore"]]]],
                "systemInstruction": ["parts": [["text": system]]],
                // It waits for the result before it goes on.
                "tools": [["functionDeclarations": tools.map { ["name": $0.name, "description": $0.about, "behavior": "BLOCKING"] }]],
                "inputAudioTranscription": [String: Any](), "outputAudioTranscription": [String: Any](), "contextWindowCompression": ["slidingWindow": [String: Any]()],
            ]])
        }
    }

    func ask(_ text: String) -> [String] {
        switch company {
        case .openAI: [json(["type": "conversation.item.create", "item": ["type": "message", "role": "user", "content": [["type": "input_text", "text": text]]]]), json(["type": "response.create"])]
        case .google: [json(["clientContent": ["turns": [["role": "user", "parts": [["text": text]]]], "turnComplete": true]])]
        }
    }

    func hear(_ sound: Data) -> String {
        switch company {
        case .openAI: json(["type": "input_audio_buffer.append", "audio": sound.base64EncodedString()])
        case .google: json(["realtimeInput": ["audio": ["data": sound.base64EncodedString(), "mimeType": "audio/pcm;rate=16000"]]])
        }
    }

    /// `quietly`: it needs no answer to this.
    func result(_ text: String, of id: String, _ name: String, quietly: Bool = false) -> [String] {
        switch company {
        case .openAI: return [json(["type": "conversation.item.create", "item": ["type": "function_call_output", "call_id": id, "output": text]])] + (quietly ? [] : [json(["type": "response.create"])])
        case .google:
            var one: [String: Any] = ["id": id, "name": name, "response": ["result": text]]
            if quietly { one["scheduling"] = "SILENT" }
            return [json(["toolResponse": ["functionResponses": [one]]])]
        }
    }

    private func json(_ value: [String: Any]) -> String {
        (try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .withoutEscapingSlashes])).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }

    // MARK: In

    func read(_ message: String) -> [LiveEvent] {
        guard let all = try? JSONSerialization.jsonObject(with: Data(message.utf8)) as? [String: Any] else { return [] }
        return company == .openAI ? readOpenAI(all) : readGoogle(all)
    }

    private func readOpenAI(_ all: [String: Any]) -> [LiveEvent] {
        switch all["type"] as? String {
        case "session.updated": return [.ready]
        case "response.output_audio.delta": return (all["delta"] as? String).flatMap { Data(base64Encoded: $0) }.map { [.sound($0)] } ?? []
        case "response.output_audio_transcript.done": return (all["transcript"] as? String).map { [.saying($0 + " ")] } ?? []
        case "conversation.item.input_audio_transcription.completed": return (all["transcript"] as? String).map { [.heard($0 + " ")] } ?? []
        case "input_audio_buffer.speech_started": return [.youBegan]
        case "error": return [.trouble((all["error"] as? [String: Any])?["message"] as? String ?? "no reason given")]
        case "response.done":
            guard let response = all["response"] as? [String: Any] else { return [.finished] }
            var events: [LiveEvent] = []
            if let use = response["usage"] as? [String: Any] {
                func count(_ side: String, _ kind: String) -> Int { (use[side] as? [String: Any])?[kind] as? Int ?? 0 }
                let again = count("input_token_details", "cached_tokens"), sound = count("input_token_details", "audio_tokens"), soundOut = count("output_token_details", "audio_tokens")
                let all = use["input_tokens"] as? Int ?? 0, out = use["output_tokens"] as? Int ?? 0
                // Which kind was sent before isn't always said. The dearer kind is taken as new.
                let new = max(0, all - again), soundIn = min(sound, new)
                events.append(.used(LiveUse(textIn: new - soundIn, soundIn: soundIn, again: min(again, all), textOut: max(0, out - soundOut), soundOut: soundOut)))
            }
            let status = response["status"] as? String
            // Cut off or stopped: a step from half an answer is never done.
            if status == "completed" {
                for item in response["output"] as? [[String: Any]] ?? [] {
                    if item["type"] as? String == "function_call", let id = item["call_id"] as? String, let name = item["name"] as? String { events.append(.call(id: id, name: name)) }
                    let text = (item["content"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "output_text" }.compactMap { $0["text"] as? String }.joined()
                    if !text.isEmpty { events.append(.text(text)) }
                }
            } else if status == "failed" {
                let why = ((response["status_details"] as? [String: Any])?["error"] as? [String: Any])?["message"] as? String
                events.append(.trouble(why ?? "no reason given"))
            }
            return events + [.finished]
        default: return []
        }
    }

    private func readGoogle(_ all: [String: Any]) -> [LiveEvent] {
        var events: [LiveEvent] = []
        if all["setupComplete"] != nil { events.append(.ready) }
        if let use = all["usageMetadata"] as? [String: Any] {
            func sound(_ side: String) -> Int { (use[side] as? [[String: Any]] ?? []).filter { $0["modality"] as? String == "AUDIO" }.compactMap { $0["tokenCount"] as? Int }.reduce(0, +) }
            let all = (use["promptTokenCount"] as? Int ?? 0) + (use["toolUsePromptTokenCount"] as? Int ?? 0)
            let out = (use["responseTokenCount"] as? Int ?? 0) + (use["thoughtsTokenCount"] as? Int ?? 0)
            let soundIn = min(sound("promptTokensDetails"), all), soundOut = min(sound("responseTokensDetails"), out)
            events.append(.used(LiveUse(textIn: all - soundIn, soundIn: soundIn, textOut: out - soundOut, soundOut: soundOut)))
        }
        for call in (all["toolCall"] as? [String: Any])?["functionCalls"] as? [[String: Any]] ?? [] {
            guard let name = call["name"] as? String else { continue }
            events.append(.call(id: call["id"] as? String ?? "", name: name))
            if name == Self.writes, let text = (call["args"] as? [String: Any])?["text"] as? String { events.append(.text(text)) }
        }
        if let content = all["serverContent"] as? [String: Any] {
            if content["interrupted"] as? Bool == true { events.append(.youBegan) }
            if let text = (content["inputTranscription"] as? [String: Any])?["text"] as? String { events.append(.heard(text)) }
            if let text = (content["outputTranscription"] as? [String: Any])?["text"] as? String { events.append(.saying(text)) }
            for part in (content["modelTurn"] as? [String: Any])?["parts"] as? [[String: Any]] ?? [] {
                if let data = (part["inlineData"] as? [String: Any])?["data"] as? String, let sound = Data(base64Encoded: data) { events.append(.sound(sound)) }
            }
            if content["turnComplete"] as? Bool == true { events.append(.finished) }
        }
        return events
    }
}
