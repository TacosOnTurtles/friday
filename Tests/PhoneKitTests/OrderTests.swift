import Foundation
import FridayCore
import Testing
@testable import PhoneKit

private let calendar: Calendar = { var one = Calendar(identifier: .gregorian); one.timeZone = TimeZone(identifier: "Asia/Kolkata")!; return one }()
/// Wednesday 30 December 2026, 10:00.
private let now = day(30, 10)
private func day(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12, year: Int = 2026) -> Date { calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))! }
private func read(_ said: String) -> Order { Order.read(said, now: now, calendar: calendar) }

@Test func reminders() {
    let tests: [(String, Order)] = [
        ("Remind me to call the bank tomorrow at 9", .remind("Call the bank", day(31, 9))),
        ("remind me tomorrow at 9 to call the bank", .remind("Call the bank", day(31, 9))),
        ("Hey Friday, can you remind me to buy milk?", .remind("Buy milk", nil)),
        ("remind me in 20 minutes to check the oven", .remind("Check the oven", day(30, 10, 20))),
        ("remind me to call Mum at 5", .remind("Call Mum", day(30, 17))),
        ("remind me at 9 to take my pills", .remind("Take my pills", day(30, 21))),
        ("remind me to pay rent on 1 January at 8 am", .remind("Pay rent", day(1, 8, month: 1, year: 2027))),
        ("add eggs to my shopping list", .remind("Eggs", nil)),
        ("remind me to stretch in half an hour", .remind("Stretch", day(30, 10, 30))),
        ("remind me about the party on Friday evening", .remind("The party", day(1, 19, month: 1, year: 2027))),
        ("set a reminder for 6:30 pm to feed the cat", .remind("Feed the cat", day(30, 18, 30))),
        ("remind me to water the plants tonight", .remind("Water the plants", day(30, 19))),
    ]
    for (said, order) in tests { #expect(read(said) == order, "\(said)") }
}

@Test func events() {
    let tests: [(String, Order)] = [
        ("Put dentist in my calendar on Friday at 4 pm for half an hour", .event("Dentist", day(1, 16, month: 1, year: 2027), minutes: 30)),
        ("schedule a meeting with Sam tomorrow at 3", .event("Meeting with Sam", day(31, 15), minutes: 60)),
        ("add lunch with Asha to my calendar tomorrow at noon", .event("Lunch with Asha", day(31, 12), minutes: 60)),
        ("create an event called standup tomorrow at 10:15 for 15 minutes", .event("Standup", day(31, 10, 15), minutes: 15)),
    ]
    for (said, order) in tests { #expect(read(said) == order, "\(said)") }
    guard case .missing("At what time?", _) = read("put dentist in my calendar tomorrow") else { Issue.record("no time"); return }
}

@Test func timersAndAlarms() {
    let tests: [(String, Order)] = [
        ("set a timer for ten minutes", .timer(seconds: 600)), ("Start a 5 minute timer", .timer(seconds: 300)), ("set a timer for 1 hour and 15 minutes", .timer(seconds: 4500)),
        ("timer for half an hour", .timer(seconds: 1800)), ("5 minute timer", .timer(seconds: 300)), ("set a timer for 90 seconds", .timer(seconds: 90)),
        ("wake me up at 6", .alarm(day(31, 6))), ("set an alarm for 7:30 am", .alarm(day(31, 7, 30))), ("set an alarm for 11", .missing("At what time?", whole: "set an alarm for 11 at ")), ("set an alarm at 11", .alarm(day(30, 11))),
        ("wake me up tomorrow at 8", .alarm(day(31, 8))), ("set an alarm for 5 pm", .alarm(day(30, 17))),
    ]
    for (said, order) in tests { #expect(read(said) == order, "\(said)") }
}

@Test func messagesAndCalls() {
    let tests: [(String, Order)] = [
        ("Write a WhatsApp message to Mum that I'll be late", .message(.whatsApp, to: "Mum", "I'll be late")),
        ("text Sam: on my way", .message(.messages, to: "Sam", "On my way")),
        ("send a message on WhatsApp saying happy new year", .message(.whatsApp, to: nil, "Happy new year")),
        ("tell Asha on WhatsApp that dinner is ready", .message(.whatsApp, to: "Asha", "Dinner is ready")),
        ("write an email to Ravi saying the report is done", .message(.mail, to: "Ravi", "The report is done")),
        ("Can you text Mum Smith on WhatsApp saying thank you", .message(.whatsApp, to: "Mum Smith", "Thank you")),
        ("send a message to Mum on WhatsApp saying I'll be late", .message(.whatsApp, to: "Mum", "I'll be late")),
        ("message Mum on what's app that I'm late", .message(.whatsApp, to: "Mum", "I'm late")),
        ("send uh WhatsApp message to Mum saying hi", .message(.whatsApp, to: "Mum", "Hi")),
        ("send a Whats App message to Mum saying hi", .message(.whatsApp, to: "Mum", "Hi")),
        ("send message to Mum saying hi on WhatsApp", .message(.whatsApp, to: "Mum", "Hi")),
        ("send hi to Mum on WhatsApp", .message(.whatsApp, to: "Mum", "Hi")),
        ("text Mum on Telegram: hi", .message(.telegram, to: "Mum", "Hi")),
        ("text Sam: I saw it on WhatsApp", .message(.messages, to: "Sam", "I saw it on WhatsApp")),
        ("text Sam that I sent it on WhatsApp", .message(.messages, to: "Sam", "I sent it on WhatsApp")),
        ("call Mum", .call("Mum")), ("Call the dentist please", .call("The dentist")),
    ]
    for (said, order) in tests { #expect(read(said) == order, "\(said)") }
    let more: [(String, Order)] = [
        ("send Mum a WhatsApp message saying hi", .message(.whatsApp, to: "Mum", "Hi")), ("send Mum a message on WhatsApp saying hi", .message(.whatsApp, to: "Mum", "Hi")),
        ("open WhatsApp and send hi to Mum", .message(.whatsApp, to: "Mum", "Hi")), ("open WhatsApp and message Mum saying hi", .message(.whatsApp, to: "Mum", "Hi")),
        ("message Mum on WhatsApp hi how are you", .message(.whatsApp, to: "Mum", "Hi how are you")),
        ("open WhatsApp and text Mum hi", .words(.whatsApp, "Mum hi", or: .message(.whatsApp, to: "Mum", "Hi"))), ("text Mum hi", .words(.messages, "Mum hi", or: .message(.messages, to: "Mum", "Hi"))),
        ("WhatsApp Mum hi", .words(.whatsApp, "Mum hi", or: .ask("WhatsApp Mum hi"))),
        ("open WhatsApp chat with Mum", .chat(.whatsApp, "Mum", call: false)), ("call Mum on WhatsApp", .chat(.whatsApp, "Mum", call: true)), ("video call Mum on what's app", .chat(.whatsApp, "Mum", call: true)),
    ]
    for (said, order) in more { #expect(read(said) == order, "\(said)") }
    for said in ["open my WhatsApp", "can you open WhatsApp for me", "open WhatsApp on my phone", "I want to open WhatsApp", "take me to WhatsApp", "show me what's app", "uh open the WhatsApp app now"] { #expect(read(said) == .open(PhoneApp(name: "WhatsApp", link: "whatsapp://")), "\(said)") }
    for said in ["WhatsApp is down", "text me the address", "is WhatsApp free?", "message size on WhatsApp", "I want to know more"] { #expect(read(said) == .ask(said), "\(said)") }
    guard case .missing("What should it say?", _) = read("send a WhatsApp message to Mum") else { Issue.record("no words"); return }
    guard case .missing(_, let whole) = read("send a message to Mum on WhatsApp") else { Issue.record("no words"); return }
    #expect(read(whole + "hi there") == .message(.whatsApp, to: "Mum", "Hi there"))
    #expect(read("what's app store") == .ask("what's app store"))
}

@Test func theRest() {
    #expect(read("what's on my calendar today") == .agenda(.today) && read("what do I have tomorrow") == .agenda(.tomorrow) && read("what's my schedule this week") == .agenda(.week))
    #expect(read("take me to Pune airport") == .map("Pune airport") && read("find coffee near me") == .map("Coffee near me"))
    #expect(read("open Spotify") == .open(PhoneApp(name: "Spotify", link: "spotify://")) && read("open the calendar app") == .open(PhoneApp(name: "Calendar", link: "calshow://")))
    #expect(read("run my Good Night shortcut") == .shortcut("Good Night"))
    #expect(read("on my Mac, make a note: call the bank") == .mac("Make a note: call the bank") && read("open Notes on my Mac") == .mac("Open Notes") && read("tell my mac to play music") == .mac("Play music"))
    guard case .site(let search) = read("search for cheap flights to Goa"), case .site(let page) = read("open github.com") else { Issue.record("no site"); return }
    #expect(search.url.absoluteString.contains("cheap%20flights%20to%20Goa") && page.url.host() == "github.com")
}

/// A question must never do something.
@Test(arguments: ["Why is the sky blue?", "how do I set an alarm", "don't remind me", "should I call Mum", "what is a timer", "who was the first person on the moon", "what is the capital of Australia", "tell me a joke", "write a poem about rain", "call it a day", "what's the meaning of schedule", "book a table", "did I set a timer", "what's on my Mac", "how are you"])
func questionsStayQuestions(_ said: String) { #expect(read(said) == .ask(said)) }

@Test func oneWrongLetterIsForgiven() {
    #expect(read("set a tier for 20 seconds") == .timer(seconds: 20) && read("set an alram for 7 am") == .alarm(day(31, 7)) && read("set a timer for 5 mintues") == .timer(seconds: 300) && read("remid me to buy milk") == .remind("Buy milk", nil))
    // Real words stay what they are.
    #expect(read("add a tiger to my shopping list") == .remind("A tiger", nil) && read("make a farm") == .ask("make a farm"))
}

@Test func whatItCantDoIsSaid() {
    for said in ["turn on the flashlight", "play some jazz", "delete all my photos", "book a table for two"] { #expect(read(said) == .ask(said) && Order.isBeyond(said), "\(said)") }
    for said in ["why is the sky blue", "write a poem", "open question: what is time?", "translate good night"] { #expect(!Order.isBeyond(said), "\(said)") }
}
