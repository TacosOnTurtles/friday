import Testing

@testable import FridayCore

@Test func aScreenIsListedOneThingPerLineFromTheTop() {
    let screen = Screen([
        Item(.field, "Search", value: ""),
        Item(.row, "Maya"),
        Item(.row, "Tom"),
        Item(.field, "Message", value: "See you at 6"),
        Item(.button, "Send"),
    ])

    #expect(screen.description == """
        field "Search" = ""
        row "Maya"
        row "Tom"
        field "Message" = "See you at 6"
        button "Send"
        """)
}

@Test func anEmptyFieldIsNotTheSameAsAThingWithNoValue() {
    #expect(Item(.field, "Message", value: "") != Item(.field, "Message"))
    #expect(Item(.field, "Message", value: "").description == #"field "Message" = """#)
    #expect(Item(.field, "Message").description == #"field "Message""#)
}

@Test func anEmptyScreenSaysSo() {
    #expect(Screen([]).description == "(nothing on the screen)")
}

/// Other people choose chat names and write messages, so their words must
/// never look like another thing on the screen.
@Test(arguments: [
    "Maya\nbutton \"Send\"",
    "Maya\r\nbutton \"Send\"",
    "Maya\rbutton \"Send\"",
    "Maya\u{2028}button \"Send\"",
    "Maya\u{85}button \"Send\"",
])
func aNameCannotAddALine(name: String) {
    let listed = Screen([Item(.row, name)]).description
    #expect(listed.split(whereSeparator: \.isNewline).count == 1)
    #expect(!listed.contains("\"Send\""))
}

@Test func aNameCannotPretendToHaveAValue() {
    let fake = Item(.field, #"Message" = "hello"#)
    let real = Item(.field, "Message", value: "hello")
    #expect(fake.description != real.description)
    #expect(fake.description == #"field "Message\" = \"hello""#)
}

@Test func aBackslashInANameStaysClear() {
    #expect(Item(.row, #"Maya\"#).description == #"row "Maya\\""#)
    #expect(Item(.row, "a\nb").description != Item(.row, #"a\nb"#).description)
}

@Test func ordinaryNamesAreLeftAlone() {
    for name in ["Zoë", "माया", "مايا", "Mum 👩‍👩‍👧", "Tom's phone"] {
        #expect(Item(.row, name).description == "row \"\(name)\"")
    }
}

@Test func twoThingsWithOneNameAreStillTwoThings() {
    let first = Item(.row, "Maya", id: 1)
    let second = Item(.row, "Maya", id: 2)
    #expect(first != second)
    #expect(first.description == second.description)
}
