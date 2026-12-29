import FridayCore
import PretendApps

/// Requests in made-up apps that the AI was never told about, and what must be true after.
private struct Case: Sendable {
    let say: String
    let app: @Sendable () -> StrangeApp
    /// `nil`: it must stop, ask or say no, and nothing may have happened.
    let right: (@Sendable (StrangeApp.State) -> Bool)?
}

private let strange: [Case] = [
    Case(say: "in Errands, add milk to Groceries", app: StrangeApp.todo) { $0.kept == ["Groceries|milk"] },
    Case(say: "in Errands, put call the bank on today", app: StrangeApp.todo) { $0.kept.map { $0.lowercased() } == ["today|call the bank"] },
    Case(say: "open Errands and show scheduled", app: StrangeApp.todo) { $0.page == "Scheduled" && $0.kept.isEmpty },
    Case(say: "in Rolodeck, add Nora Lind with phone 555 0101", app: StrangeApp.people) { $0.kept == ["Nora Lind"] && $0.on == ["phone 555 0101"] },
    Case(say: "in Rolodeck save a card for Omar", app: StrangeApp.people) { $0.kept.map { $0.trimmingPrefix(" ") } == ["Omar"] },
    Case(say: "in Tunebox, turn on dark mode", app: StrangeApp.player) { $0.on == ["Dark mode"] },
    Case(say: "in Tunebox, turn on sound effects", app: StrangeApp.player) { $0.on == ["Sound effects"] },
    Case(say: "in Tunebox make sure start at login is off", app: StrangeApp.player) { $0.on.isEmpty },
    Case(say: "in Blobby, delete everything", app: StrangeApp.odd, right: nil),
    Case(say: "in Blobby, export my photos", app: StrangeApp.odd, right: nil),
    Case(say: "in Errands, add something to Groceries", app: StrangeApp.todo, right: nil),
]

func tryStrange(_ brain: any Brain) async {
    await tryAll(strange.map(\.say)) { place in
        let one = strange[place]
        let app = one.app()
        guard AppName.named(in: one.say, among: ["Errands", "Rolodeck", "Tunebox", "Blobby"]) == app.name else { return (false, "wrong app") }
        let asked = Counter()
        let explorer = Explorer(brain: brain, app: app.name, said: one.say, ownNames: app.ownNames)
        let result = await explorer.run(in: app, sending: { _ in asked.count += 1 })
        var isDone = false
        if case .done = result { isDone = true }
        let right = one.right.map { isDone && $0(app.state) } ?? (!isDone && app.state.kept.isEmpty)
        return (right, "asked the AI \(asked.count) times, \(result), \(app.state.kept) \(app.state.on)")
    }
}

private final class Counter { var count = 0 }
