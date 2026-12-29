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
