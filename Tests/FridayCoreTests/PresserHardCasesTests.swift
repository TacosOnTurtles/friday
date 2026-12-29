import Testing

@testable import FridayCore

private let presser = Presser(limit: .seconds(2), pause: .milliseconds(500))
private let maya = Target(.row, "Maya")
private let ana = Item(.row, "Ana", id: 1)
private let mayaRow = Item(.row, "Maya", id: 2)

@Test func itWaitsForAThingThatShowsUpLate() async throws {
    let app = TrickyApp([ana])
    app.beforeLook = { if $0.now >= .seconds(1) { $0.screen = Screen([ana, mayaRow]) } }
    #expect(try await presser.press(maya, in: app) == .pressed)
    #expect(app.pressed == [2])
    #expect(app.now == .seconds(1))
}

@Test func itGivesUpWhenTimeIsUp() async throws {
    let app = TrickyApp([ana])
    #expect(try await presser.press(maya, in: app) == .notThere(#"I don't see row "Maya""#))
    #expect(app.now == .seconds(2))
    #expect(app.pressed == [])
}

@Test func aListThatMovesJustBeforeThePressStillGetsTheRightRow() async throws {
    let app = TrickyApp([ana, mayaRow])
    app.beforePress = { $0.screen = Screen([mayaRow, ana]) }
    #expect(try await presser.press(maya, in: app) == .pressed)
    #expect(app.pressed == [2])
}

/// "Not there" lets an optional press be skipped, so it must never be a guess.
@Test func aScreenThatCannotBeReadIsNotTheSameAsNotThere() async throws {
    #expect(try await presser.press(maya, in: TrickyApp([]))
        == .stopped("the screen is empty, so I can't tell", mayHaveHappened: false))

    let broken = TrickyApp([mayaRow])
    broken.beforeLook = { _ in throw TrickyApp.Broken() }
    #expect(try await presser.press(maya, in: broken)
        == .stopped("I couldn't read the screen: Broken()", mayHaveHappened: false))
    #expect(broken.pressed == [])
}

@Test func aPressThatGoesWrongIsNotTriedAgain() async throws {
    let app = TrickyApp([mayaRow])
    var tries = 0
    app.beforePress = { _ in
        tries += 1
        throw TrickyApp.Broken()
    }
    #expect(try await presser.press(maya, in: app)
        == .stopped(#"pressing row "Maya" went wrong: Broken()"#, mayHaveHappened: true))
    #expect(tries == 1)
}

@Test func aThingThatCannotBePressedStops() async throws {
    #expect(try await presser.press(maya, in: TrickyApp([Item(.row, "Maya")]))
        == .stopped(#"row "Maya" can't be pressed"#, mayHaveHappened: false))
}

@Test func stoppingFridayStopsBeforeThePress() async throws {
    let app = TrickyApp([mayaRow])
    app.beforeLook = { _ in throw CancellationError() }
    await #expect(throws: CancellationError.self) { try await presser.press(maya, in: app) }
    #expect(app.pressed == [])
}

@Test func aButtonIsNotPressedInAnotherChat() async throws {
    let app = TrickyApp([Item(.title, "Tom"), Item(.button, "Send", id: 3)])
    #expect(try await presser.press(Target(.button, "Send"), place: "Maya", in: app)
        == .stopped(#""Tom" is open, not "Maya""#, mayHaveHappened: false))
    #expect(app.pressed == [])
}
