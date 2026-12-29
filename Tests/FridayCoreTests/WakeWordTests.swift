import Testing

@testable import FridayCore

@Test func heyFridayIsHeard() {
    #expect(WakeWord.request(in: "Hey Friday, tell Maya I'll be late.") == "Tell Maya I'll be late")
    #expect(WakeWord.request(in: "Hello, Friday. What's 5 times 3?") == "What's 5 times 3")
    #expect(WakeWord.request(in: "Hey Friday") == "")
}

@Test func theDayFridayIsIgnored() {
    for words in [
        "See you on Friday", "Friday works for me", "Hello, Friday is fine", "Hi, Friday works", "I said hey Friday to it", "Is it Friday?", "Hey, Friday morning?",
        "Next Friday we fly", "Hello there", "",
    ] { #expect(WakeWord.request(in: words) == nil, "\(words)") }
}

@Test func onlyAClearYesIsAYes() {
    for words in ["Yes.", "yes please", "Yeah, send it", "Sure", "Haan", "Okay, go ahead"] { #expect(WakeWord.answer(in: words) == true, "\(words)") }
    for words in ["No.", "Don't send it", "Wait, stop", "nahi", "yes, no, cancel"] { #expect(WakeWord.answer(in: words) == false, "\(words)") }
    for words in ["", "Yes I saw him at the shop today", "Send Maya a card", "hmm", "yes but later"] { #expect(WakeWord.answer(in: words) == nil, "\(words)") }
}
