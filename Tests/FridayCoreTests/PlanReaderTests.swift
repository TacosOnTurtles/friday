import Testing

@testable import FridayCore

/// What was wrong with a plan, as text. Empty if it was accepted.
private func problems(_ text: String) -> String {
    do {
        _ = try Plan(reading: text)
        return ""
    } catch {
        return "\(error)"
    }
}

private let everyStep = #"""
    open "Chat"
    see field "Search" = ""
    maybe press button "Not now"
    gone button "Not now"
    press row "Maya"
    see title "Maya"
    type field "Message" "She said \"hi\" \\o/ 👋"
    see field "Message" = "She said \"hi\" \\o/ 👋"
    ask "Send it now?"
    confirm "Send this to Maya"
    key "Return"
    see field "Message" = ""
    done "Sent to Maya"
    """#

@Test func everyKindOfStepIsRead() throws {
    let plan = try Plan(reading: everyStep)
    #expect(plan.lines.map(\.step) == [
        .open(app: "Chat"),
        .check(.see(Target(.field, "Search"), value: "")),
        .maybePress(Target(.button, "Not now")),
        .check(.gone(Target(.button, "Not now"))),
        .press(Target(.row, "Maya")),
        .check(.see(Target(.title, "Maya"), value: nil)),
        .type(field: "Message", text: #"She said "hi" \o/ 👋"#),
        .check(.see(Target(.field, "Message"), value: #"She said "hi" \o/ 👋"#)),
        .ask("Send it now?"),
        .confirm("Send this to Maya"),
        .key(.enter),
        .check(.see(Target(.field, "Message"), value: "")),
        .done("Sent to Maya"),
    ])
}

@Test func aPrintedPlanReadsBackTheSame() throws {
    let plan = try Plan(reading: everyStep)
    #expect(plan.lines.map(\.step.description).joined(separator: "\n") == everyStep)
}

@Test func anyNameOnTheScreenCanBeWrittenInAPlan() throws {
    for name in ["a\nb", "tab\there", #"back\slash"#, "\u{2028}", "\u{7}", #"" = "x"#, "माया", "👩‍👩‍👧"] {
        let step = Step.check(.see(Target(.row, "x" + name), value: name))
        #expect(try Plan(reading: "\(step)\ndone \"ok\"").lines.first?.step == step)
    }
}

@Test func blankLinesAreSkippedButCounted() throws {
    let plan = try Plan(reading: "\n  see row \"Maya\"  \r\n\r\ndone \"ok\"\n")
    #expect(plan.lines.map(\.number) == [2, 4])
}

@Test(arguments: [
    (#"pres row "Maya""#, #"unknown step "pres""#),
    (#"Press row "Maya""#, #"unknown step "Press""#),
    (#""Maya""#, "must start with a step"),
    (#"press "Maya""#, "should look like: press KIND"),
    (#"press row "Maya" "Tom""#, "should look like: press KIND"),
    (#"press person "Maya""#, #"unknown kind "person""#),
    (#"press row "Maya"#, "a quote is not closed"),
    (#"press row “Maya”"#, "should look like: press KIND"),
    (#"press row """#, "is empty"),
    (#"press row "  ""#, "is empty"),
    (#"maybe type field "a" "b""#, "should look like: maybe press"),
    (#"type button "Send" "Hi""#, "should look like: type field"),
    (#"type field "Message" """#, "is empty"),
    (#"key "Tab""#, #"unknown key "Tab""#),
    (#"key "Cmd+Q""#, "unknown key"),
    (#"see field "Message" ="#, "should look like: see KIND"),
    (#"see field "Message" = "Hi" extra"#, "should look like: see KIND"),
    (#"see row "a\qb""#, "a backslash in quotes"),
    (#"see row "a\u{zz}""#, "code should look like"),
    (#"see row "a\u{41""#, "code should look like"),
    (#"see row "a\"#, "a backslash in quotes"),
])
func aBadLineIsRefused(line: String, reason: String) {
    let found = problems("see row \"Ana\"\n\(line)\ndone \"ok\"")
    #expect(found.hasPrefix("line 2: "), "\(found)")
    #expect(found.contains(reason), "\(found)")
}

@Test func everyBadLineIsNamedAtOnce() {
    #expect(problems("jump\nsee row \"Maya\"\nfly\ndone \"ok\"") == """
        line 1: unknown step "jump"
        line 3: unknown step "fly"
        """)
}

// MARK: Rules for the whole plan

@Test(arguments: [
    #"open "Chat""#, #"press row "Maya""#, #"maybe press button "Not now""#,
    #"type field "Message" "Hi""#, #"key "Return""#,
])
func aStepThatChangesSomethingNeedsACheckRightAfterIt(step: String) {
    let reason = "line 1: this step has no check after it; add a see or gone line"
    #expect(problems("\(step)\ndone \"ok\"") == reason)
    #expect(problems("\(step)\nask \"Go on?\"\nsee row \"Maya\"\ndone \"ok\"") == reason)
    #expect(problems("\(step)\npress row \"Tom\"\nsee title \"Tom\"\ndone \"ok\"") == reason)
    #expect(problems("\(step)\nsee row \"Maya\"\ndone \"ok\"") == "")
    #expect(problems("\(step)\ngone row \"Maya\"\ndone \"ok\"") == "")
}

/// A Tab jumps to another field and a new line can send too early.
@Test(arguments: ["\t", "\n", "\r", "\u{2028}", "\u{2029}", "\u{85}", "\u{b}", "\u{1b}"])
func typedTextCannotHoldATabOrANewLine(bad: String) {
    let plan = "\(Step.type(field: "Message", text: "Hi\(bad)there"))\nsee field \"Message\"\ndone \"ok\""
    #expect(problems(plan) == "line 1: typed text can't hold a Tab, a new line or another control character")
}

@Test func aRawTabInTypedTextIsRefusedToo() {
    #expect(problems("type field \"Message\" \"Hi\tthere\"\nsee field \"Message\"\ndone \"ok\"").contains("a Tab"))
}

@Test func aPlanThatWasCutOffIsRefused() {
    #expect(problems("press row \"Maya\"\nsee title \"Maya\"") == "line 2: the plan must end with done")
    #expect(problems("done \"ok\"\nsee row \"Maya\"\ndone \"ok\"") == "line 1: done must be the last line")
}

@Test(arguments: ["", "\n  \n"])
func anEmptyPlanIsRefused(text: String) {
    #expect(problems(text) == "line 1: the plan is empty")
}

@Test func badLinesAndBrokenRulesAreNamedTogetherInOrder() {
    #expect(problems("press row \"Maya\"\ndone \"ok\"\nfly") == """
        line 1: this step has no check after it; add a see or gone line
        line 2: done must be the last line
        line 3: unknown step "fly"
        """)
}
