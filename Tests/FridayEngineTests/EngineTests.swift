import Foundation
import FridayCore
import MacHands
import Testing

@testable import FridayEngine

private let apps = ["Clock", "Reminders", "Calendar", "Calculator", "Notes", "WhatsApp", "Safari", "Voice Memos"].map {
    InstalledApp(name: $0, url: URL(filePath: "/Applications/\($0).app"), bundleID: "test.\($0)")
}

@Test func theRightAppIsPickedWithoutAI() {
    for (said, app) in [
        ("set a timer for 5 minutes", "Clock"), ("remind me to call mum", "Reminders"), ("what is 5 times 3", "Calculator"), ("make a note: buy milk", "Notes"),
        ("whatsapp myself hi", "WhatsApp"), ("remind me on WhatsApp to pay", "WhatsApp"), ("open Safari", "Safari"), ("add a meeting at 3", "Calendar"),
    ] { #expect(Engine.app(for: said, among: apps)?.name == app, "\(said)") }
    for said in ["tell Maya I'm late", "do it", "hello"] { #expect(Engine.app(for: said, among: apps) == nil, "\(said)") }
}

@Test func onlyOpeningNeedsNoAI() {
    #expect(Engine.onlyOpens("Open Safari", "Safari") && Engine.onlyOpens("hey Friday, please open the Voice Memos app", "Voice Memos"))
    #expect(!Engine.onlyOpens("open Safari and search cats", "Safari"))
}

@Test func whatWasUsedAddsUpPerDayAndBrain() {
    var all: [Spent] = []
    all = Spent.adding(BrainAnswer(text: "", tokensIn: 100, tokensOut: 5, dollars: 0.01), from: "A", to: all)
    all = Spent.adding(BrainAnswer(text: "", tokensIn: 50, tokensOut: 5, dollars: 0.02), from: "A", to: all)
    all = Spent.adding(BrainAnswer(text: "", tokensIn: 7, tokensOut: 1), from: "B", to: all)
    #expect(all.count == 2 && all[0].calls == 2 && all[0].tokensIn == 150 && abs(all[0].dollars - 0.03) < 1e-9 && all[0].isPriced && !all[1].isPriced)
}

@Test func whatFridayRemembersIsOnlyForYou() throws {
    let store = Store(URL.temporaryDirectory.appending(path: "friday-test-\(UUID().uuidString)"))
    defer { try? FileManager.default.removeItem(at: store.folder) }
    #expect(store.history().isEmpty)
    try store.save([Entry(said: "hi", app: "Notes", ending: .done, words: "ok", seconds: 1, usedAI: true)])
    #expect(store.history().map(\.said) == ["hi"])
    let mode = try FileManager.default.attributesOfItem(atPath: store.folder.appending(path: "history.json").path)[.posixPermissions] as? Int
    #expect(mode == 0o600)
}
