import FridayCore
import Testing

@testable import MacHands

@Test func aMessageForClaudeCodeStaysWhole() {
    #expect(ClaudeSession.link("Fix a&b = 100% #1\nnow")?.absoluteString == "claude://code/new?q=Fix%20a%26b%20%3D%20100%25%20%231%0Anow")
    #expect(ClaudeSession.link("")?.absoluteString == "claude://code/new")
    #expect(ClaudeSession.link(String(repeating: "a", count: 2001)) == nil)
    #expect(ClaudeSession.link("a\u{1B}b") == nil)
}

@Test func returnIsPressedOnlyOverTheVeryWords() {
    #expect(ClaudeSession.holds("fix  the\nlogin ", "fix the login"))
    #expect(!ClaudeSession.holds("fix the login and more", "fix the login") && !ClaudeSession.holds("", "fix"))
}

@Test func delicateMessagesAreAlwaysAskedAbout() {
    for words in ["delete the branch", "sudo do it", "use the API key", "run a | b", "my card is 4111111111111111"] { #expect(ClaudeSession.isDelicate(words), "\(words)") }
    #expect(!ClaudeSession.isDelicate("fix the login page"))
}

@Test func theMacTellsHowItIsDoing() async throws {
    let now = await Vitals.now(Set(Vital.allCases))
    let memory = try #require(now.memory), processor = try #require(now.processor), disk = try #require(now.diskFree)
    #expect((1...100).contains(memory) && (0...100).contains(processor) && disk > 0)
}
