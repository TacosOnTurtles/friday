import Foundation
import FridayCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's own AI, on this device. It needs no key and no internet, and nothing leaves the device. It is small: good for short questions, not for plans.
public struct AppleBrain: Brain {
    public let name = "Apple, on this device"
    public init() {}

    /// Why it can't be used, or `nil` if it can.
    public static var trouble: String? {
        #if canImport(FoundationModels)
        guard #available(macOS 26, iOS 26, *) else { return "Apple's AI needs a newer system" }
        switch SystemLanguageModel.default.availability {
        case .available: return nil
        case .unavailable(.deviceNotEligible): return "This device doesn't have Apple Intelligence"
        case .unavailable(.appleIntelligenceNotEnabled): return "Turn on Apple Intelligence in Settings first"
        case .unavailable(.modelNotReady): return "Apple's AI is still being downloaded"
        case .unavailable: return "Apple's AI isn't ready"
        }
        #else
        return "Apple's AI needs a newer system"
        #endif
    }

    public func answer(system: String, prompt: String) async throws -> BrainAnswer {
        if let trouble = Self.trouble { throw BrainTrouble(trouble) }
        #if canImport(FoundationModels)
        if #available(macOS 26, iOS 26, *) {
            do {
                let answer = try await LanguageModelSession(instructions: system).respond(to: prompt, options: GenerationOptions(temperature: 0.3, maximumResponseTokens: 600))
                return BrainAnswer(text: answer.content)
            } catch let error as LanguageModelSession.GenerationError {
                switch error {
                case .guardrailViolation, .refusal: throw BrainTrouble("Apple's AI doesn't want to answer that")
                case .exceededContextWindowSize: throw BrainTrouble("That is too long for Apple's AI")
                case .unsupportedLanguageOrLocale: throw BrainTrouble("Apple's AI doesn't speak that language yet")
                default: throw BrainTrouble("Apple's AI didn't answer")
                }
            }
        }
        #endif
        throw BrainTrouble("Apple's AI needs a newer system")
    }
}
