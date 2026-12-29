import Testing

@testable import FridayCore

private let mayasChat = Screen([
    Item(.field, "Search", value: ""),
    Item(.row, "Maya", id: 1),
    Item(.row, "Tom", id: 2),
    Item(.title, "Maya"),
    Item(.text, "Is Tom coming?"),
    Item(.field, "Message", value: "See you at 6", id: 3),
    Item(.button, "Send", id: 4),
])

@Test func aRightScreenGetsAYesWithItsProof() {
    #expect(mayasChat.answer(.see(Target(.title, "Maya"), value: nil)) == .yes(#"I see title "Maya""#))
    #expect(mayasChat.answer(.see(Target(.field, "Message"), value: "See you at 6"))
        == .yes(#"field "Message" says "See you at 6""#))
    #expect(mayasChat.answer(.see(Target(.field, "Search"), value: "")).isYes)
    #expect(mayasChat.answer(.gone(Target(.button, "Not now"))) == .yes(#"button "Not now" is gone"#))
}

@Test func aNoSaysWhatIsThereInstead() {
    #expect(mayasChat.answer(.see(Target(.title, "Tom"), value: nil)) == .no(#"I don't see title "Tom"; I see "Maya""#))
    #expect(mayasChat.answer(.see(Target(.field, "Message"), value: "Hi"))
        == .no(#"field "Message" says "See you at 6", not "Hi""#))
    #expect(mayasChat.answer(.gone(Target(.row, "Tom"))) == .no(#"I still see row "Tom""#))
    #expect(Screen([Item(.text, "Hi")]).answer(.see(Target(.title, "Tom"), value: nil))
        == .no(#"I don't see title "Tom", or any other title"#))
}

/// Each of these looks a bit like Maya's chat being open. None of them is.
@Test(arguments: [
    Item(.title, "Maya's mum"), Item(.title, "Mayank"), Item(.title, "Maya Work"),    Item(.title, "Mаya"),  // the last one has a Cyrillic letter
    Item(.title, ""), Item(.row, "Maya"), Item(.text, "Maya"), Item(.text, #"title "Maya""#),
    Item(.field, "To", value: "Maya"),
])
func aNearMatchIsNotAYes(item: Item) {
    #expect(!Screen([item]).answer(.see(Target(.title, "Maya"), value: nil)).isYes)
}

@Test(arguments: ["see you at 6", "See you at 6 ", "See you at 6!", "See you at", "", nil] as [String?])
func onlyTheExactTextIsAYes(value: String?) {
    let screen = Screen([Item(.field, "Message", value: value)])
    #expect(!screen.answer(.see(Target(.field, "Message"), value: "See you at 6")).isYes)
}

@Test func twoFieldsWithOneNameMustBothHoldTheText() {
    let target = Check.see(Target(.field, "Message"), value: "Hi")
    #expect(!Screen([Item(.field, "Message", value: "Hi"), Item(.field, "Message", value: "")]).answer(target).isYes)
    #expect(Screen([Item(.field, "Message", value: "Hi"), Item(.field, "Message", value: "Hi")]).answer(target).isYes)
}

@Test(arguments: ["Maya", "maya", "MAYA", " Maya ", "\u{200E}Maya\u{200E}", "Mayá", "Maya (typing…)", "Chat with Maya", "Mayank, Maya"])
func somethingThatMightStillBeThereIsNotGone(name: String) {
    #expect(!Screen([Item(.row, name)]).answer(.gone(Target(.row, "Maya"))).isYes)
}

@Test func anotherNameDoesNotBlockGone() {
    let screen = Screen([Item(.row, "Mayank"), Item(.title, "Maya")])
    #expect(screen.answer(.gone(Target(.row, "Maya"))).isYes)
}

@Test func anEmptyScreenProvesNothing() {
    #expect(!Screen([]).answer(.gone(Target(.row, "Maya"))).isYes)
    #expect(!Screen([]).answer(.see(Target(.row, "Maya"), value: nil)).isYes)
}

@Test func invisibleMarksAndTwoWaysToWriteAnAccentDoNotMatter() {
    #expect(Screen([Item(.title, "\u{200E}Zoe\u{308} ")]).answer(.see(Target(.title, "Zoë"), value: nil)).isYes)
}

@Test func capitalsAndAccentsDoNotMatterAndTheScreensSpellingIsQuoted() {
    #expect(Screen([Item(.title, "Zoë")]).answer(.see(Target(.title, "zoe"), value: nil)) == .yes("I see title \"Zoë\""))
}
