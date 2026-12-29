import Foundation
import Testing

@testable import FridayUI

private let rightCommand = Shortcut(modifiers: ["⌘"], side: .right)

@Test func theSideOfAKeyCounts() {
    // The low bits are what a Mac keyboard sends for each side.
    let right = HeldModifiers(raw: 0x100000 | 0x10), left = HeldModifiers(raw: 0x100000 | 0x8)
    #expect(right.matches(rightCommand) && !left.matches(rightCommand))
    #expect(left.matches(Shortcut(modifiers: ["⌘"], side: .either)))
    #expect(!HeldModifiers(raw: 0x100000 | 0x18).matches(rightCommand), "both are down")
    #expect(!HeldModifiers(raw: 0x120000 | 0x10 | 0x2).matches(rightCommand), "with ⇧ it is another shortcut")
    #expect(!HeldModifiers(raw: 0).matches(rightCommand))
}

@Test func itKnowsWhenTwoShortcutsMeet() {
    #expect(Shortcut(modifiers: ["⌥"], side: .either).overlaps(Shortcut(modifiers: ["⌥"], side: .right)))
    #expect(!Shortcut(modifiers: ["⌥"], side: .left).overlaps(Shortcut(modifiers: ["⌥"], side: .right)))
    #expect(!rightCommand.overlaps(Shortcut(key: 49, name: "Space", modifiers: ["⌘"])))
    #expect(rightCommand.text == "Right ⌘")
}

@Test func theOldUsualKeyMakesWayButYourOwnStays() throws {
    let old = #"{"talkKey":{"key":49,"name":"Space","modifiers":["⌥"]},"glass":true}"#
    let read = Settings.read(Data(old.utf8))
    #expect(read.talkKey == .usualTalk && read.glass)
    let own = #"{"talkKey":{"key":2,"name":"D","modifiers":["⌃"]}}"#
    #expect(Settings.read(Data(own.utf8)).talkKey.text == "⌃ D")
    // Picked again on purpose, it stays.
    var again = Settings()
    again.talkKey = Shortcut(key: 49, name: "Space", modifiers: ["⌥"])
    #expect(Settings.read(try JSONEncoder().encode(again)).talkKey == again.talkKey)
}
