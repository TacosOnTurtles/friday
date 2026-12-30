import AppIntents

/// Opens Friday, already listening. For the Action button, Control Center, Siri and Shortcuts.
struct TalkIntent: AppIntent {
    static let title: LocalizedStringResource = "Talk to Friday"
    static let description = IntentDescription("Opens Friday, and listens.")
    static let openAppWhenRun = true
    /// The app says what this does. In the widget it stays empty.
    @MainActor static var act: (() -> Void)?

    @MainActor func perform() async throws -> some IntentResult {
        Self.act?()
        return .result()
    }
}
