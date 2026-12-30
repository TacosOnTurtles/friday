import AppIntents
import PhoneKit

/// Asks without opening the app: "Hey Siri, ask Friday".
struct AskIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask Friday"
    static let description = IntentDescription("A question, or something small to do, such as a reminder. Friday answers without opening.")
    @Parameter(title: "What", requestValueDialog: "What can I do for you?") var words: String

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let answer = await FridayPhoneApp.phone.quietly(words)
        return .result(value: answer, dialog: "\(answer)")
    }
}

struct FridayShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TalkIntent(), phrases: ["Talk to \(.applicationName)", "Open \(.applicationName) and listen"], shortTitle: "Talk", systemImageName: "sparkle")
        AppShortcut(intent: AskIntent(), phrases: ["Ask \(.applicationName)", "Ask \(.applicationName) something"], shortTitle: "Ask", systemImageName: "text.bubble")
    }
}
