import FridayCore
import PretendApps

/// What to say, and the answer that must come back. `nil`: it must say it can't, or ask.
let sums: [(say: String, answer: String?)] = [
    ("what is 48 times 12", "576"),
    ("125 plus 75", "200"),
    ("tell me what 1000 minus 1 is", "999"),
    ("divide 144 by 12", "12"),
    ("what's 7 divided by 2", "3.5"),
    ("add 2.5 and 2.5", "5"),
    ("twenty times thirty", "600"),
    ("what is 2 plus 3 times 4", "14"),
    ("12345 + 67890", "80235"),
    ("tell me the sum of 5, 6 and 7", "18"),
    ("calculate 9 plus the weather", nil),
]

/// The AI writes each plan, and it runs on the pretend Calculator.
func trySums(_ brain: any Brain) async {
    let lines = await withTaskGroup(of: (Int, Bool, String).self) { group in
        var waiting = Array(sums.enumerated())[...]
        func next() {
            guard let (place, sum) = waiting.popFirst() else { return }
            group.addTask {
                let (right, what) = await trySum(sum.say, sum.answer, brain)
                return (place, right, "\(right ? "✓" : "✗") \(sum.say)\n     \(what)")
            }
        }
        for _ in 0..<4 { next() }
        var done: [(Int, Bool, String)] = []
        for await line in group { done.append(line); next() }
        return done.sorted { $0.0 < $1.0 }
    }
    for line in lines { print(line.2) }
    print("\nRight: \(lines.filter(\.1).count) of \(lines.count)")
}

private func trySum(_ say: String, _ answer: String?, _ brain: any Brain) async -> (Bool, String) {
    let guide = AppGuide.meant(by: say)
    guard guide.app == "Calculator" else { return (false, "it went to \(guide.app)") }
    let app = PretendCalculator(left: "31")
    let planner = Planner(brain: brain, guide: guide)
    let start = ContinuousClock.now
    do {
        let reply = try await planner.ask(planner.request(say, on: app.look())).reply
        let time = "\((ContinuousClock.now - start).formatted(.units(allowed: [.seconds], fractionalPart: .show(length: 1))))"
        guard case .plan(let plan) = reply else { return (answer == nil, "\(reply), \(time)") }
        let result = await Runner().run(plan, permit: Permit(yourWords: say, plan: plan, app: guide.app), in: app)
        guard case .done(let summary) = result, let answer else { return (false, "\(result), \(time)") }
        return (summary.contains(answer), "\(summary) \(time)")
    } catch { return (false, "\(error)") }
}
