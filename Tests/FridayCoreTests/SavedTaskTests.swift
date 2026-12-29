import Testing

@testable import FridayCore

private func plan(_ name: String, _ text: String?, send: Bool = true) throws -> Plan {
    var lines = #"open "Chat"|see field "Search"|press row "\#(name)"|see title "\#(name)""#
    if let text { lines += #"|type field "Message" "\#(text)"|see field "Message" = "\#(text)""# }
    if send { lines += #"|press button "Send"|see field "Message" = ""|see text "\#(text ?? "")""# }
    return try Plan(reading: (lines + #"|done "I told \#(name) that \#(text ?? "")""#).replacing("|", with: "\n"))
}

private func learn(_ words: String, _ name: String, _ text: String?, send: Bool = true) throws -> SavedTask? {
    SavedTask(learningFrom: words, plan: try plan(name, text, send: send), app: "Chat")
}

private let tell = try! learn("tell Maya I'll be late", "Maya", "I'll be late")!

@Test func theNameAndTheMessageBecomeBlanksAndAreNotKept() throws {
    #expect(tell.words == "tell ‹who› ‹what›")
    var kept = ""
    dump(tell, to: &kept)
    #expect(!kept.contains("Maya") && !kept.contains("late"))
    #expect(tell.steps.last == #"done "Sent to ‹who›.""#)
    #expect(try learn("message Tom: are you free?", "Tom", "are you free?")?.words == "message ‹who›: ‹what›")
    #expect(try learn("type 'See you' to Maya but don't send it", "Maya", "See you", send: false)?.words == "type '‹what›' to ‹who› but don't send it")
    #expect(try learn("open Maya's chat", "Maya", nil, send: false)?.words == "open ‹who›'s chat")
    #expect(try learn("Maya ko bolo main late ho jaunga", "Maya", "Main late ho jaunga")?.words == "‹who› ko bolo ‹what›")
}

@Test func whatCannotBeRepeatedSafelyIsNotSaved() throws {
    #expect(try learn("ask Zoe if she got the parcel", "Zoe", "Did you get the parcel?") == nil, "the AI changed the words")
    #expect(try learn("tell my boss Tom hi", "Tom", "hi") == nil, "boss would be kept")
    #expect(try learn("tell Tom about the divorce, saying hi", "Tom", "hi") == nil)
    #expect(try learn("tell Maya hi hi", "Maya", "hi") == nil, "it can't tell which hi was meant")
}

@Test func aFilledPlanIsTheSameTaskForSomeoneElse() throws {
    let filled = try tell.plan(.init(who: "Tom", what: #"I'm "outside" \ here"#))
    #expect(filled.lines.map(\.step).contains(.type(field: "Message", text: #"I'm "outside" \ here"#)))
    #expect(filled.lines.last?.step == .done("Sent to Tom."))
    #expect(!filled.lines.map(\.step.description).joined().contains("‹"))
    // A message that looks like a blank is only a message.
    #expect(try tell.plan(.init(who: "Tom", what: "‹who›")).lines.map(\.step).contains(.type(field: "Message", text: "‹who›")))
}

@Test func everyWayToReadTheNameIsGiven() {
    #expect(tell.fillings(for: "Tell Maya's mum hello there").map(\.who) == ["Maya's", "Maya's mum", "Maya's mum hello"])
    #expect(tell.fillings(for: "tell Tom I'm outside").first == .init(who: "Tom", what: "I'm outside"))
}

/// Each needs other words than the ones said, or isn't this task at all. The AI must do it.
@Test(arguments: [
    "tell Maya to call me", "tell Maya that I'm late", "tell Maya and Tom hi", "tell Ana she left her bag", "tell Maya if you can come",
    "tell Maya hi but don't send it", "tell Maya hi and then tell Tom bye", "tell Maya where I am", "tell Maya", "tell", "",
    "ask Maya are you free", "open Maya's chat", "tell Maya hi, also open Tom's chat", "draft hi to Maya", "please don't tell Maya I'm late",
    "tell Tom hi in French", "tell Maya Tom and Ana hi", "tell Tom my address", "tell Tom it was great but make it funny", "tell Tom I'm late and ask Ana to wait",
    "tell Tom I'll be late, no wait, I'll be early", "tell Tom back", "tell Tom in an hour hi", "tell Tom everything", "tell Tom I'm sorry politely",
])
func theseAreNotRepeats(words: String) {
    let ways = tell.fillings(for: words).filter { ["Maya", "Ana", "Tom"].contains($0.who) }
    #expect(ways == [], "\(words)")
}

@Test func exactWordsInQuotesNeedNoRewording() throws {
    let quoted = try #require(try learn("text Ravi \"call me\"", "Ravi", "call me"))
    #expect(quoted.fillings(for: "text Tom \"tell her that she won\"") == [.init(who: "Tom", what: "tell her that she won")])
}

@Test(arguments: ["my location", "money", "500 rupees", "the photo", "a hug", "my number"])
func aThingToSendIsNotAMessage(thing: String) throws {
    let send = try #require(try learn("send good morning to Maya", "Maya", "good morning"))
    #expect(send.fillings(for: "send \(thing) to Tom") == [])
    #expect(send.fillings(for: "send good night to Tom") == [.init(who: "Tom", what: "good night")])
}
