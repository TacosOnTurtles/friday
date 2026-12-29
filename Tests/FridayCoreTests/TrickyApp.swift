@testable import FridayCore

/// Runs a change of its own just before each look, press or typing.
final class TrickyApp: TargetApp {
    struct Broken: Error {}

    var screen: Screen
    var beforeLook: (TrickyApp) throws -> Void = { _ in }
    var beforePress: (TrickyApp) throws -> Void = { _ in }
    var beforeTyping: (TrickyApp) throws -> Void = { _ in }
    var pressed: [Int] = []
    var typed: [String] = []
    var keys: [Step.Key] = []
    private(set) var now: Duration = .zero

    init(_ items: [Item]) { screen = Screen(items) }

    func look() throws -> Screen {
        try beforeLook(self)
        return screen
    }

    func press(_ id: Int) throws {
        try beforePress(self)
        pressed.append(id)
    }

    func type(_ text: String, into id: Int) throws {
        try beforeTyping(self)
        typed.append(text)
        if let place = screen.items.firstIndex(where: { $0.id == id }) {
            screen.items[place].value = (screen.items[place].value ?? "") + text
        }
    }

    func clear(_ id: Int) {}
    func open(_ name: String) {}
    func key(_ key: Step.Key) { keys.append(key) }
    func scroll(_ direction: ScrollDirection) {}
    func wait(_ time: Duration) { now += time }
}
