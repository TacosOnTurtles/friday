import Foundation
import FridayCore
import MacHands
import Synchronization

/// Does what you said, start to end. The app and the Terminal both use it.
public struct Engine: Sendable {
    /// What you see while it works.
    public enum Event: Equatable, Sendable {
        case opening(String)
        case thinking
        /// Takes one picture of this app's window, for your question.
        case looking(String)
        /// One finished step in plain words, and how many of the known steps are proven.
        case step(String, proven: Int, of: Int)
        case learned(String)
        /// How it is being done. The last one counts.
        case way(Approach)
    }

    public enum Outcome: Equatable, Sendable {
        case done(String, usedAI: Bool)
        /// You asked a question, and this is the answer. Nothing on the Mac was touched.
        case answered(String, usedAI: Bool)
        /// Friday can't or won't.
        case cannot(String)
        case stopped(String)
        /// It asked you something and got no answer.
        case unanswered(String)
    }

    /// What it needs from you.
    public struct You: Sendable {
        public var tell: @Sendable (Event) -> Void
        /// Only a clear yes is true.
        public var agree: @Sendable (Question) async -> Bool
        /// A question about something that is missing. `nil`: no answer.
        public var answer: @Sendable (String) async -> String?

        public init(tell: @escaping @Sendable (Event) -> Void, agree: @escaping @Sendable (Question) async -> Bool, answer: @escaping @Sendable (String) async -> String?) {
            (self.tell, self.agree, self.answer) = (tell, agree, answer)
        }
    }

    public var brain: @Sendable () async throws -> any Brain
    /// Asked first in an app nobody prepared, if you picked one. `brain` takes over when it fails.
    public var live: (@Sendable () async throws -> (any LiveSteps)?)?
    public var store = Store()
    /// Your own list of apps that Friday must leave alone.
    public var blocked: Set<String> = []
    public var learns = true
    /// Hears about each answer, for counting what was used.
    public var answered: @Sendable (String, BrainAnswer) -> Void = { _, _ in }
    public var mouseStops = true
    /// Whether a message to Claude Code waits for your yes. Delicate ones always do.
    public var asksForClaude = true
    /// What you two said in the last minutes, so that "and in French?" makes sense.
    public var before: [Planner.Exchange] = []

    /// A test puts its own here, so that no browser opens.
    var openSite: @Sendable (Site, [InstalledApp], Set<String>) async throws -> String

    /// A test puts its own here, so that no picture is taken.
    var frontWindow: @Sendable (Set<String>) async throws -> FrontWindow = { try await FrontWindow.now(blocked: $0) }

    public init(brain: @escaping @Sendable () async throws -> any Brain) {
        self.brain = brain
        openSite = { try await FrontApp.open($0, among: $1, blocked: $2) }
    }

    // MARK: Which app

    /// The app you mean, or `nil` if it isn't clear.
    public static func app(for said: String, among installed: [InstalledApp] = InstalledApp.all()) -> InstalledApp? {
        func find(_ name: String) -> InstalledApp? { installed.first { $0.name == name } }
        if let named = AppName.named(in: said, among: installed.map(\.name)) { return find(named) }
        let guide = AppGuide.meant(by: said).app
        if guide == AppGuide.notes.app || guide == AppGuide.whatsapp.app { return find(guide) }
        let words = said.lowercased().split { !$0.isLetter }.map(String.init)
        // Everyday things whose app nobody says.
        for (hints, app) in [(["timer", "alarm", "stopwatch"], "Clock"), (["remind", "reminder", "reminders", "todo"], "Reminders"), (["event", "meeting", "appointment"], "Calendar")]
        where words.contains(where: hints.contains) { return find(app) }
        return guide == AppGuide.chat.app ? nil : find(guide)
    }

    /// "Open Safari" and nothing more needs no AI.
    static func onlyOpens(_ said: String, _ app: String) -> Bool {
        let words = said.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { !["please", "the", "app", "up", "my", "can", "you", "friday", "hey"].contains($0) }
        return ["open", "launch", "start"].contains { words == [$0] + app.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
    }

    // MARK: Doing it

    /// `stop` can be set from anywhere, at any time.
    public func perform(_ said: String, stop: StopSignal, with you: You) async -> (outcome: Outcome, app: String) {
        let said = said.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.isEmpty else { return (.unanswered("You said nothing"), "") }
        let installed = InstalledApp.all()
        let quick = Quick.read(said, apps: installed.map(\.name))
        let looks = quick == nil && Glance.asked(said)
        let known = quick == nil && !looks ? Self.app(for: said, among: installed) : nil
        if quick == nil, known == nil, !looks, let reply = SmallTalk.reply(to: said) { return (.answered(reply, usedAI: false), "") }

        let task = Mutex<Task<Outcome, Never>?>(nil)
        let watch = UserWatch(stop) { task.withLock { $0?.cancel() } }
        // Before anything else, so that Esc works while Friday thinks and asks too.
        guard watch.start() else { return (.cannot("I can't see the Esc key, so you couldn't stop me. Please turn on Accessibility for Friday"), known?.name ?? "") }
        defer { watch.end() }
        watch.giveMouse()
        // While Friday waits for you, the mouse is yours.
        var asked = you
        let mouseStops = mouseStops, moves = Mutex(false)
        asked.agree = { question in
            watch.giveMouse()
            // Time to move your hand away after pressing the button.
            defer { if mouseStops { watch.takeMouse(grace: 2) } }
            return await you.agree(question)
        }
        asked.answer = { question in
            watch.giveMouse()
            defer { if mouseStops, moves.withLock({ $0 }) { watch.takeMouse() } }
            return await you.answer(question)
        }
        let yours = asked, used = Mutex(known?.name ?? "")
        let work = Task.detached { () -> Outcome in
            do {
                if let quick { return try await perform(quick, among: installed, stop: stop, with: yours) }
                if looks { return try await look(said, with: yours) }
                var words = said, app = known
                if app == nil {
                    switch try await route(said, among: installed, with: yours) {
                    case .end(let outcome): return outcome
                    case .app(let found, let all): (app, words) = (found, all)
                    }
                }
                guard let app else { return .cannot("I can't find that app on this Mac") }
                used.withLock { $0 = app.name }
                guard !blocked.contains(app.bundleID) else { return .cannot("You told me to leave \(app.name) alone") }
                you.tell(.opening(app.name))
                moves.withLock { $0 = true }
                if mouseStops { watch.takeMouse() }
                return try await run(words, in: app, stop: stop, with: yours)
            } catch is CancellationError { return .stopped("Stopped") } catch let why as QuickTrouble { return .cannot("\(why)") } catch let why as PlanRefused {
                return .cannot("The AI's plan isn't one I can follow, so nothing was done. \(why)")
            } catch { return .stopped("\(error)") }
        }
        task.withLock { $0 = work }
        if stop.why != nil { work.cancel() }
        let outcome = await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
        let app = used.withLock { $0 }
        if let why = stop.why {
            switch outcome {
            case .done, .answered: break
            default: return (.stopped("Stopped: \(why)"), app)
            }
        }
        return (outcome, app)
    }

    // MARK: Small things, without AI

    private func perform(_ quick: Quick, among installed: [InstalledApp], stop: StopSignal, with you: You) async throws -> Outcome {
        do {
            switch quick {
            case .site(let site): return .done(try await openSite(site, installed, blocked), usedAI: false)
            case .key(let key): return .done(try await FrontApp.press(key, blocked: blocked), usedAI: false)
            case .vitals(let which): return .answered(await Vitals.now(which).sentence(whole: which.count == Vital.allCases.count), usedAI: false)
            case .claude(let message):
                if !message.isEmpty, asksForClaude || ClaudeSession.isDelicate(message) {
                    var question = Question(risk: .send, description: "Send this to Claude Code?")
                    (question.who, question.what) = ("Claude Code", message)
                    guard await you.agree(question) else { return .stopped("I didn't send it") }
                }
                try Task.checkCancellation()
                you.tell(.opening("Claude"))
                return .done(try await ClaudeSession.start(message, stop: stop), usedAI: false)
            }
        } catch let why as QuickTrouble { return .cannot("\(why)") }
    }

    // MARK: Words that name no app

    enum Way: Equatable {
        case end(Outcome)
        /// The app, and your words with what you added.
        case app(InstalledApp, String)
    }

    func route(_ said: String, among installed: [InstalledApp], with you: You) async throws -> Way {
        let router = Router(brain: try await brain())
        var exchanges: [Planner.Exchange] = []
        while true {
            let sent = router.request(said, exchanges: exchanges, before: before)
            try store.save(Data(sent.description.utf8), store.lastSent)
            you.tell(.thinking)
            you.tell(.way(.once))
            let (route, answer) = try await router.ask(sent)
            answered(router.brain.name, answer)
            try Task.checkCancellation()
            switch route {
            case .answer(let words): return .end(.answered(words, usedAI: true))
            case .look: return .end(try await look(([said] + exchanges.map(\.answer)).joined(separator: "\n"), asksFirst: true, with: you))
            case .site(let address):
                guard let url = Site.address(address) else { return .end(.cannot("I don't know that website")) }
                return .end(.done(try await openSite(Site(url: url, name: url.host() ?? address), installed, blocked), usedAI: true))
            case .app(let name):
                guard let app = Self.called(name, among: installed) else { return .end(.cannot("That needs \(name), and I can't find it on this Mac")) }
                return .app(app, ([said] + exchanges.map(\.answer)).joined(separator: "\n"))
            case .need(let missing):
                guard exchanges.count < 2, let more = await you.answer(missing) else { return .end(.unanswered(missing)) }
                // Often only the app was missing, and then there is no need to ask the AI again.
                if let app = Self.called(more, among: installed) { return .app(app, ([said] + exchanges.map(\.answer) + ["in " + more]).joined(separator: "\n")) }
                exchanges.append(.init(question: missing, answer: more))
            }
        }
    }

    // MARK: Looking at your screen

    /// One picture of the window in front, one answer. Nothing is pressed, and what the picture says can't start anything.
    func look(_ said: String, asksFirst: Bool = false, with you: You) async throws -> Outcome {
        do {
            // Which window it is comes first, so that your yes is for that one.
            let window = try await frontWindow(blocked)
            let brain = try await brain()
            if asksFirst {
                guard await you.agree(Question(risk: nil, description: "Look at \(window.app)? One picture of its window goes to \(brain.name)")) else { return .stopped("I didn't look") }
            }
            try Task.checkCancellation()
            you.tell(.looking(window.app))
            you.tell(.way(.once))
            let picture = try await window.picture()
            try Task.checkCancellation()
            let sent = Glance.request(said, of: window.app, before: before)
            try store.save(Data("\(sent.description)\n(and one picture of the window of \(window.app), \(max(1, picture.count / 1000)) KB. It isn't kept.)".utf8), store.lastSent)
            let answer = try await brain.answer(system: sent.system, prompt: sent.prompt, picture: picture)
            answered(brain.name, answer)
            return .answered(Glance.read(answer.text), usedAI: true)
        } catch let why as QuickTrouble { return .cannot("\(why)") } catch is CantSee { return .cannot("This AI can't look at pictures. You can pick another in Brain and keys") }
    }

    /// The AI only says a name. Plain code finds it among the apps that are here.
    static func called(_ name: String, among installed: [InstalledApp]) -> InstalledApp? {
        func plain(_ name: String) -> String { name.lowercased().filter { $0.isLetter || $0.isNumber } }
        let wanted = plain(name)
        return installed.first { plain($0.name) == wanted } ?? installed.first { plain($0.name) == wanted + "app" || "apple" + plain($0.name) == wanted }
    }

    private func run(_ said: String, in app: InstalledApp, stop: StopSignal, with you: You) async throws -> Outcome {
        if let known = Prepared.all.first(where: { $0.guide.app == app.name }) {
            if Self.onlyOpens(said, app.name) {
                try await AppHands(known.app, at: app.url, stop: stop).open(app.name)
                return .done("\(app.name) is open", usedAI: false)
            }
            return try await runPrepared(said, known, at: app.url, stop: stop, with: you)
        }
        guard let allowed = AllowedApp.other(app) else { return .cannot("I never touch \(app.name)") }
        if Self.onlyOpens(said, app.name) {
            try await AppHands(allowed, at: app.url, stop: stop).open(app.name)
            return .done("\(app.name) is open", usedAI: false)
        }
        return try await explore(said, app, allowed, stop: stop, with: you)
    }

    // MARK: Apps it knows

    private struct Prepared: Sendable {
        let app: AllowedApp, guide: AppGuide
        static let all = [Prepared(app: .calculator, guide: .calculator), Prepared(app: .notes, guide: .notes), Prepared(app: .whatsapp, guide: .whatsapp)]
        /// Repeats come to WhatsApp once sending has proven itself there.
        var repeats: Bool { guide.app != AppGuide.whatsapp.app }
    }

    private func runPrepared(_ said: String, _ place: Prepared, at url: URL, stop: StopSignal, with you: You) async throws -> Outcome {
        let name = place.guide.app
        let hands = AppHands(place.app, at: url, stop: stop)
        try await hands.open(name)
        let tasks = place.repeats ? try? store.tasks() : nil
        var old: SavedTask?
        if let known = try await tasks?.find(said, app: name, in: hands) {
            you.tell(.way(.memory))
            let result = await run(known.plan, known.permit, hands, with: you)
            guard case .stopped(let why) = result, stop.why == nil, try await why.becauseTheAppChanged(hands) else { return outcome(of: result, usedAI: false) }
            guard try await why.takeBackWhatWasTyped(for: known.permit, in: hands) else { return .stopped("\(name) has changed, and I can't tell what is in its box now") }
            old = known.task
        }
        let planner = Planner(brain: try await brain(), guide: place.guide)
        let screen = try await hands.look()
        var exchanges: [Planner.Exchange] = []
        while true {
            let sent = planner.request(said, exchanges: exchanges, on: screen)
            try store.save(Data(sent.description.utf8), store.lastSent)
            you.tell(.thinking)
            you.tell(.way(.once))
            let (reply, answer) = try await planner.ask(sent)
            answered(planner.brain.name, answer)
            try Task.checkCancellation()
            switch reply {
            case .cannot(let why): return .cannot(why)
            case .need(let missing):
                guard exchanges.count < 2, let more = await you.answer(missing) else { return .unanswered(missing) }
                exchanges.append(.init(question: missing, answer: more))
            case .plan(let plan):
                // What you answered counts as your words too. The AI's question doesn't.
                let yours = ([said] + exchanges.map(\.answer)).joined(separator: "\n")
                let result = await run(plan, Permit(yourWords: yours, plan: plan, app: name), hands, with: you)
                if case .done = result, learns, exchanges.isEmpty, var tasks, let task = tasks.learn(said, plan: plan, app: name, replacing: old) {
                    try? store.save(tasks)
                    you.tell(.learned(task.words))
                }
                return outcome(of: result, usedAI: true)
            }
        }
    }

    private func run(_ plan: Plan, _ permit: Permit, _ hands: AppHands, with you: You) async -> RunResult {
        let steps = plan.lines.filter { $0.step.plain != nil }.count
        var proven = 0
        return await Runner().run(plan, permit: permit, in: hands) { question in
            let yes = await you.agree(question)
            if yes { hands.approve(question) }
            return yes
        } report: { line, _ in
            guard let plain = line.step.plain else { return }
            proven += 1
            you.tell(.step(plain, proven: proven, of: steps))
        }
    }

    private func outcome(of result: RunResult, usedAI: Bool) -> Outcome {
        switch result {
        case .done(let summary), .paused(let summary): .done(summary, usedAI: usedAI)
        case .refused(let why): .cannot("That isn't allowed, so I didn't start. \(why.problems.first?.reason ?? "")")
        case .stopped(let stop): .stopped(stop.unproven == nil ? stop.why : "\(stop.why). \(stop.unproven!.step.plain ?? "The last step") may have happened, so please look")
        }
    }

    // MARK: Any other app

    private func explore(_ said: String, _ app: InstalledApp, _ allowed: AllowedApp, stop: StopSignal, with you: You) async throws -> Outcome {
        guard let live = try await live?() else {
            let brain = Counted(brain: try await brain(), answered: answered)
            return try await explore(said, app, allowed, asking: brain, way: .steps, stop: stop, with: you)
        }
        let first = LiveFirst(live, backup: brain, answered: answered, took: { you.tell(.way($0)) })
        do {
            let outcome = try await explore(said, app, allowed, asking: first, way: nil, stop: stop, with: you)
            await first.close()
            return outcome
        } catch {
            await first.close()
            throw error
        }
    }

    /// `way`: `nil` if the brain says so itself.
    private func explore(_ said: String, _ app: InstalledApp, _ allowed: AllowedApp, asking brain: any Brain, way: Approach?, stop: StopSignal, with you: You) async throws -> Outcome {
        let recipes = (try? store.recipes()) ?? Recipes()
        var said = said, log = ""
        for _ in 0..<3 {
            var explorer = Explorer(brain: brain, app: app.name, said: said, ownNames: app.ownNames())
            // A live brain gives one or two steps at a time, so it is asked more often.
            explorer.mostTurns = way == nil ? 20 : 9
            var proven = 0
            let result = await explorer.run(in: AppHands(allowed, at: app.url, stop: stop), knowing: recipes, sending: { sent in
                log += sent.description + "\n"
                try store.save(Data(log.utf8), store.lastSent)
                you.tell(.thinking)
                if let way { you.tell(.way(way)) }
            }, report: { line, _ in
                guard let plain = line.step.plain else { return }
                proven += 1
                // How many are left is not known here.
                you.tell(.step(plain, proven: proven, of: proven + 1))
            }, agree: you.agree)
            try Task.checkCancellation()
            switch result {
            case .done(let summary, let recipe, let usedAI):
                if !usedAI { you.tell(.way(.memory)) }
                if let recipe, learns {
                    var recipes = recipes
                    recipes.learn(recipe)
                    try? store.save(recipes)
                    you.tell(.learned(recipe.shown))
                }
                return .done(summary, usedAI: usedAI)
            case .need(let question):
                guard let more = await you.answer(question) else { return .unanswered(question) }
                said += "\n" + more
            case .cannot(let why): return .cannot(why)
            case .stopped(let why): return .stopped(why)
            }
        }
        return .stopped("I still don't have what I need")
    }
}

private struct Counted: Brain {
    let brain: any Brain
    let answered: @Sendable (String, BrainAnswer) -> Void
    var name: String { brain.name }

    func answer(system: String, prompt: String) async throws -> BrainAnswer { count(try await brain.answer(system: system, prompt: prompt)) }
    func answer(system: String, prompt: String, picture: Data) async throws -> BrainAnswer { count(try await brain.answer(system: system, prompt: prompt, picture: picture)) }

    private func count(_ answer: BrainAnswer) -> BrainAnswer {
        answered(name, answer)
        return answer
    }
}

extension Step {
    /// For the star bar. `nil` for a check, which is part of the step before it.
    public var plain: String? {
        switch self {
        case .open(let app): "Opened \(app)"
        case .press(let target), .maybePress(let target): target.kind == .row ? "Opened \(target.name)" : "Pressed \(target.name)"
        case .type(let field, _): field.hasPrefix("Unnamed") ? "Typed it" : "Typed in \(field)"
        case .key(let key): "Pressed \(key.rawValue)"
        case .check, .read, .ask, .done, .look: nil
        }
    }
}
