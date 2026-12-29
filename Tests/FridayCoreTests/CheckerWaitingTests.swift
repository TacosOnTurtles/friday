import PretendApps
import Testing

@testable import FridayCore

/// Shows one made-up screen after another, one per look. The last one stays.
private final class ScriptedApp: TargetApp {
    enum Look { case shows(Screen), fails, cancelled }
    struct Broken: Error {}

    private var looks: [Look]
    private(set) var lookCount = 0
    private(set) var now: Duration = .zero
    /// How long one look takes.
    let lookTime: Duration

    init(_ looks: [Look], lookTime: Duration = .zero) {
        self.looks = looks
        self.lookTime = lookTime
    }

    func look() throws -> Screen {
        lookCount += 1
        now += lookTime
        switch looks.count > 1 ? looks.removeFirst() : looks[0] {
        case .shows(let screen): return screen
        case .fails: throw Broken()
        case .cancelled: throw CancellationError()
        }
    }

    func press(_ id: Int) {}
    func type(_ text: String, into id: Int) {}
    func clear(_ id: Int) {}
    func open(_ name: String) {}
    func key(_ key: Step.Key) {}
    func scroll(_ direction: ScrollDirection) {}
    func wait(_ time: Duration) { now += time }
}

private let checker = Checker(limit: .seconds(2), pause: .milliseconds(500))
private let popup = ScriptedApp.Look.shows(Screen([Item(.row, "Maya"), Item(.button, "Not now")]))
private let noPopup = ScriptedApp.Look.shows(Screen([Item(.row, "Maya")]))
private let blank = ScriptedApp.Look.shows(Screen([]))
private let popupGone = Check.gone(Target(.button, "Not now"))

private func pressTom(delay: Duration) throws -> PretendChat {
    let app = PretendChat(["Ana", "Tom"])
    let rows = app.screen.items.filter { $0.kind == .row }
    try app.press(try #require(rows[0].id))
    app.delay = delay
    try app.press(try #require(rows[1].id))
    return app
}

@Test func itWaitsForASlowChatToOpen() async throws {
    let app = try pressTom(delay: .milliseconds(1200))
    #expect(try await checker.check(.see(Target(.title, "Tom"), value: nil), in: app).isYes)
    #expect(app.now == .milliseconds(1500))
}

@Test func aChatThatOpensTooLateIsANo() async throws {
    let app = try pressTom(delay: .seconds(3))
    #expect(try await checker.check(.see(Target(.title, "Tom"), value: nil), in: app)
        == .no(#"I don't see title "Tom"; I see "Ana""#))
    #expect(app.now == .seconds(2))
}

@Test func itLooksOneLastTimeWhenTimeIsUp() async throws {
    let app = try pressTom(delay: .seconds(2))
    #expect(try await checker.check(.see(Target(.title, "Tom"), value: nil), in: app).isYes)
}

@Test func aFastAppIsNotKeptWaiting() async throws {
    let app = try pressTom(delay: .zero)
    #expect(try await checker.check(.see(Target(.title, "Tom"), value: nil), in: app).isYes)
    #expect(app.now == .zero)
}

@Test func goneMustHoldForTwoLooks() async throws {
    let flicker = ScriptedApp([noPopup, popup])
    #expect(try await checker.check(popupGone, in: flicker) == .no(#"I still see button "Not now""#))

    let closed = ScriptedApp([popup, noPopup])
    #expect(try await checker.check(popupGone, in: closed).isYes)
    #expect(closed.lookCount == 3)
}

@Test func goneOnlyAtTheVeryEndIsANo() async throws {
    let app = ScriptedApp([popup, popup, popup, popup, noPopup])
    #expect(try await checker.check(popupGone, in: app) == .no("it only just went away, so I can't be sure"))
}

@Test func aScreenThatStaysBlankIsNeverGone() async throws {
    #expect(!(try await checker.check(popupGone, in: ScriptedApp([popup, blank])).isYes))
}

@Test func aFailedLookIsTriedAgainAndNeverAYes() async throws {
    #expect(try await checker.check(popupGone, in: ScriptedApp([.fails, noPopup])).isYes)
    guard case .no(let why) = try await checker.check(popupGone, in: ScriptedApp([.fails])) else {
        Issue.record("said yes without seeing the screen")
        return
    }
    #expect(why.hasPrefix("I couldn't read the screen"))
}

@Test func slowLooksCountTowardTheLimit() async throws {
    let app = ScriptedApp([popup], lookTime: .seconds(1))
    #expect(!(try await checker.check(popupGone, in: app).isYes))
    #expect(app.lookCount == 2)
}

@Test func stoppingFridayStopsTheChecker() async throws {
    await #expect(throws: CancellationError.self) {
        try await checker.check(popupGone, in: ScriptedApp([popup, .cancelled]))
    }
}
