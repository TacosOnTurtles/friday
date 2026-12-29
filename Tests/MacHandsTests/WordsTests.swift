import AppKit
import Testing

@testable import MacHands

/// The same calls, on a real text box of our own, which needs no permission.
@MainActor @Test func wordsAreReadFromARealTextBox() throws {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: .titled, backing: .buffered, defer: true)
    let box = NSTextView(frame: window.contentLayoutRect)
    window.contentView = box
    #expect(box.accessibilityNumberOfCharacters() == 0)
    box.string = "Zoë 🎂"
    #expect(box.accessibilityNumberOfCharacters() == "Zoë 🎂".utf16.count, "letters are counted the way the code expects")
    #expect(box.accessibilityString(for: NSRange(location: 0, length: box.accessibilityNumberOfCharacters())) == "Zoë 🎂")
}
