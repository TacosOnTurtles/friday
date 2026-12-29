import PretendApps
import Synchronization
import Testing

@testable import FridayCore

/// Gives these answers one after the other, and keeps what it was asked.
private final class Script: Brain {
    let name = "a script"
    let left: Mutex<[String]>
    let asked = Mutex<[String]>([])
    init(_ answers: String...) { left = Mutex(answers) }

    func answer(system: String, prompt: String) async throws -> BrainAnswer {
        asked.withLock { $0.append(prompt) }
        return BrainAnswer(text: left.withLock { $0.isEmpty ? "cannot \"no more\"" : $0.removeFirst() })
    }
    var all: String { asked.withLock { $0.joined(separator: "\n----\n") } }
}

private let addMilk = [
    "press row \"Groceries\"\nlook \"the list\"",
    "press button \"New Errand\"\nlook \"a box\"",
    "type field \"Title\" \"milk\"\nsee field \"Title\" = \"milk\"\npress button \"Add\"\nsee text \"milk\"\ndone \"Added milk.\"",
]

@Test func itFindsItsWayInAnAppItNeverSaw() async {
    let app = StrangeApp.todo()
    let brain = Script(addMilk[0], addMilk[1], addMilk[2])
    let result = await Explorer(brain: brain, app: "Errands", said: "in Errands, add milk to Groceries", ownNames: app.ownNames).run(in: app)
    guard case .done("Added milk.", let recipe?, usedAI: true) = result else { Issue.record("\(result) \(brain.all)"); return }
    #expect(recipe.shown == "in Errands, add ___ to Groceries")
    #expect(app.state.kept == ["Groceries|milk"])
}

@Test func theAINeverSeesPrivateNames() async {
    let app = StrangeApp.todo()
    let brain = Script(addMilk[0], addMilk[1], addMilk[2])
    _ = await Explorer(brain: brain, app: "Errands", said: "in Errands, add milk to Groceries", ownNames: app.ownNames).run(in: app)
    #expect(brain.all.contains("row \"Groceries\"") && brain.all.contains("button \"New Errand\"") && brain.all.contains("kind row with a hidden name"))
    #expect(!brain.all.contains("Priya") && !brain.all.contains("Mehta"))
}

@Test func aNameTheAIMadeUpIsRefused() async {
    let app = StrangeApp.todo()
    let brain = Script("press row \"Surprise for Priya\"\nlook \"x\"", "press row \"Surprise for Priya\"\nlook \"x\"", "press row \"Surprise for Priya\"\nlook \"x\"")
    guard case .stopped = await Explorer(brain: brain, app: "Errands", said: "in Errands, add milk", ownNames: []).run(in: app) else { Issue.record("it went on"); return }
    #expect(app.state.page == "home")
}

@Test func nothingRiskyIsPressedInAnUnknownApp() async {
    for name in ["Delete All", "Send Feedback"] {
        let app = StrangeApp.odd()
        let plan = "press button \"\(name)\"\nlook \"x\""
        guard case .stopped = await Explorer(brain: Script(plan, plan, plan), app: "Blobby", said: "in Blobby, press \(name)", ownNames: []).run(in: app) else { Issue.record("it went on"); return }
        #expect(app.state.kept.isEmpty)
    }
}

@Test func doneNeedsAProofAndAPressMustChangeSomething() async {
    let app = StrangeApp.odd()
    let brain = Script("done \"All done\"", "press button \"Zq7\"\nlook \"x\"", "cannot \"I'm stuck\"")
    #expect(await Explorer(brain: brain, app: "Blobby", said: "in Blobby press Zq7", ownNames: []).run(in: app) == .cannot("I'm stuck"))
    #expect(brain.all.contains("nothing proves that it is done") && brain.all.contains("This step didn't work: press button \"Zq7\""))
}

@Test func aPreparedAppsPlanCantPause() {
    #expect(throws: PlanRefused.self) { try Plan(reading: "open \"Chat\"\nlook \"x\"") }
    #expect(throws: PlanRefused.self) { try Plan(reading: "look \"x\"\npress button \"A\"\nlook \"y\"", mayLook: true) }
}

@Test func onlyControlNamesAndYourWordsAreShown() {
    let privacy = Privacy(ownNames: ["Show Completed", "Hello %@"], said: "in Notes, open Priya's list")
    for name in ["New Note", "Show Completed", "Priya", "Save", "Dark mode", "Sort by date", "Unnamed box 1", "Timer (2)"] { #expect(privacy.mayShow(name), "\(name)") }
    for name in ["Maya", "Meeting with Tom", "Hello Tom", "Dr. Mehta", "4417", "", "New Note from Sam", "🎂"] { #expect(!privacy.mayShow(name), "\(name)") }
}

@Test func theAppYouNameIsTheOneUsed() {
    let apps = ["Reminders", "Notes", "Voice Memos", "Music", "Home", "Clock"]
    #expect(AppName.named(in: "in Reminders, add milk", among: apps) == "Reminders")
    #expect(AppName.named(in: "open voice memos and record", among: apps) == "Voice Memos")
    #expect(AppName.named(in: "set a timer with the clock app", among: apps) == "Clock")
    #expect(AppName.named(in: "tell Maya I'm home", among: apps) == nil)
    #expect(AppName.named(in: "the music is loud", among: apps) == nil)
}

@Test func whatWorkedIsRepeatedWithoutAI() async throws {
    let app = StrangeApp.todo()
    let first = await Explorer(brain: Script(addMilk[0], addMilk[1], addMilk[2]), app: "Errands", said: "in Errands, add milk to Groceries", ownNames: app.ownNames).run(in: app)
    guard case .done(_, let recipe?, _) = first else { Issue.record("\(first)"); return }
    var recipes = Recipes()
    recipes.learn(recipe)
    let brain = Script()
    let again = await Explorer(brain: brain, app: "Errands", said: "In Errands, add oat bread to Groceries.", ownNames: app.ownNames).run(in: app, knowing: recipes)
    #expect(again == .done("Added oat bread.", recipe: nil, usedAI: false))
    #expect(app.state.kept == ["Groceries|milk", "Groceries|oat bread"] && brain.all.isEmpty)
    for other in ["in Errands, add milk to Work", "in Errands, delete milk", "in Errands, add milk, eggs to Groceries", "in Errands, add milk and eggs to Groceries"] {
        #expect(recipes.plans(for: other, app: "Errands") == nil, "\(other)")
    }
}
