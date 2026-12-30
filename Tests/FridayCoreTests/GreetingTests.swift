import Testing
@testable import FridayCore

@Test(arguments: [
    ("Good morning.", "Good morning!"), ("Friday. Good morning.", "Good morning!"), ("Hey, good morning Friday", "Good morning!"),
    ("Good evening", "Good evening!"), ("good afternoon friday", "Good afternoon!"), ("Namaste", "Namaste!"), ("Hello", "Hi!"),
]) func fridayGreetsYouBackTheSameWay(said: String, start: String) throws {
    let reply = try #require(SmallTalk.reply(to: said))
    #expect(reply.hasPrefix(start), "\(said) → \(reply)")
}

@Test func aGreetingWithHerNameCallsHer() {
    #expect(WakeWord.request(in: "Good morning, Friday.") == "Good morning")
    #expect(WakeWord.request(in: "Good evening Friday") == "Good evening")
    #expect(WakeWord.request(in: "Good morning Friday, open Notes") == "Open Notes")
    #expect(WakeWord.request(in: "Hey Friday, good morning") == "Good morning")
    #expect(WakeWord.request(in: "Hey Friday") == "")
}

@Test func theDayIsStillTheDay() {
    for heard in ["Good Friday is in April", "Good Friday", "Good morning, Friday works for me", "Friday morning", "It was a good morning on Friday"] {
        #expect(WakeWord.request(in: heard) == nil, "\(heard)")
    }
}
