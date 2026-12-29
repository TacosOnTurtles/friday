// Friday with real hands, in the practice window only.
// Start it with ./friday, so that the Mac asks about Friday and not about the Terminal.

import AppKit
import Brains
import FridayCore
import MacHands
import Synchronization

setvbuf(stdout, nil, _IOLBF, 0)
let words = Array(CommandLine.arguments.dropFirst())
guard words.count >= 5, let shell = pid_t(words[0]) else {
    print("Start Friday with ./friday")
    exit(2)
}
let practiceApp = URL(filePath: words[1])
let plans = words[2]
let claude = words[3]
let command = words[4]
let rest = Array(words.dropFirst(5))

// Control-C ends the script that started Friday. Friday must end with it.
Thread.detachNewThread {
    while kill(shell, 0) == 0 { usleep(100_000) }
    exit(1)
}

func isAllowed(ask: Bool = false) -> Bool {
    AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": ask] as CFDictionary)
}

func allow() {
    if isAllowed() { return print("Accessibility is on for Friday. Next: ./friday look") }
    _ = isAllowed(ask: true)
    print("Your Mac is asking about Friday. Open System Settings, Privacy & Security, Accessibility, and turn Friday on.")
    print("Waiting for up to 3 minutes...")
    for _ in 0..<180 {
        sleep(1)
        if isAllowed() { return print("\nAccessibility is on for Friday. Next: ./friday look") }
    }
    print("\nIt's still off. Run ./friday allow again when you are ready.")
}

/// Asks in the Terminal. Only "y" or "yes" is a yes. No answer in 30 seconds is a no.
@Sendable func ask(_ question: Question) -> Bool {
    tcflush(STDIN_FILENO, TCIFLUSH)
    print("\n  ? \(question)\n    Click here, then type y for yes. Anything else is no: ", terminator: "")
    fflush(stdout)
    var input = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
    let answer = poll(&input, 1, 30_000) > 0 ? readLine()?.lowercased() : nil
    print("")
    return answer == "y" || answer == "yes"
}

/// Everyone in the practice window is made up, so starting it again loses nothing.
func startAgain() async {
    let running = NSRunningApplication.runningApplications(withBundleIdentifier: "dev.friday.practice")
    running.forEach { $0.terminate() }
    for _ in 0..<30 where running.contains(where: { kill($0.processIdentifier, 0) == 0 }) {
        try? await Task.sleep(for: .milliseconds(100))
    }
}

// One watch for the whole command, so that Esc counts between two runs as well.
let signal = StopSignal()
let running = Mutex<Task<RunResult, Never>?>(nil)
let watch = UserWatch(signal, onFirstEsc: { print("  · Esc once. Press it again to stop.") }) {
    running.withLock { $0?.cancel() }
}

/// Runs one plan in a fresh practice window. True if every step was proven.
func run(_ name: String, quiet: Bool = false) async -> Bool {
    let plan: Plan
    do { plan = try Plan(reading: String(contentsOfFile: "\(plans)/\(name).txt", encoding: .utf8)) } catch {
        print("The plan was refused:\n\(error)")
        return false
    }
    await startAgain()
    var permit = Permit(app: "Chat", people: ["Maya"], actions: [.press, .type])
    if name.hasPrefix("send") { permit.actions.insert(.risky(.send)) }
    return await run(plan, permit: permit, quiet: quiet)
}

/// Runs a plan in the practice window as it is.
func run(_ plan: Plan, permit: Permit, quiet: Bool = false) async -> Bool {
    let task = Task.detached { [permit] in
        let hands = AppHands(.practice, at: practiceApp, stop: signal)
        return await Runner().run(plan, permit: permit, in: hands) { question in
            watch.giveMouse()
            defer { watch.takeMouse() }
            return ask(question)
        } report: { line, proof in
            if !quiet { print("  ✓ \(line.number). \(line.step)\n       \(proof)") }
        }
    }
    running.withLock { $0 = task }
    // It may have been stopped just before there was anything to cancel.
    if signal.why != nil { task.cancel() }
    let result = await task.value
    switch result {
    case .done(let summary):
        if !quiet { print("\nDone: \(summary)") }
        return true
    case .refused(let why): print("✗ Refused. The plan never started:\n\(why)")
    case .stopped(let stop):
        if let why = signal.why { print("\n✋ You stopped me: \(why).") }
        print("\n✗ \(stop)")
    }
    return false
}

// MARK: Your own words

/// Where the last request to the AI is kept, so you can read all of it. Only on this Mac.
let lastSent = practiceApp.deletingLastPathComponent().appending(path: "last-sent-to-ai.txt")

/// Which way to reach Claude you chose. Your subscription, unless you said otherwise.
func brain() async throws -> any Brain {
    guard UserDefaults.standard.string(forKey: "brain") == "key" else { return try await ClaudeCode(at: claude) }
    guard let key = KeyStore.read() else { throw NothingDone("there is no API key saved; run ./friday brain key") }
    return ClaudeAPI(key: key)
}

func chooseBrain() async {
    switch rest.first {
    case "claude": UserDefaults.standard.set("claude", forKey: "brain")
    case "forget":
        KeyStore.forget()
        UserDefaults.standard.set("claude", forKey: "brain")
        print("Your API key is gone from the Keychain.")
    case "key":
        var letters = [CChar](repeating: 0, count: 300)
        // What you paste isn't shown.
        guard readpassphrase("Paste your Claude API key, then press Return. It won't show: ", &letters, letters.count, 0) != nil else { return }
        let key = String(decoding: letters.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        letters.withUnsafeMutableBytes { _ = memset_s($0.baseAddress, $0.count, 0, $0.count) }
        guard key.hasPrefix("sk-ant-") else { return print("That doesn't look like a Claude API key, so I didn't save it.") }
        do { try KeyStore.save(key) } catch { return print("I couldn't save it: \(error)") }
        UserDefaults.standard.set("key", forKey: "brain")
    default: break
    }
    do { print("Friday uses \(try await brain().name).") } catch { print("Not ready: \(error)") }
}

func question(_ text: String) -> String? {
    tcflush(STDIN_FILENO, TCIFLUSH)
    print("\n  ? \(text)\n    ", terminator: "")
    fflush(stdout)
    let answer = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return answer.isEmpty ? nil : answer
}

/// Your words in, one plan out, then the plan is run as any other.
func doWhatYouSaid() async {
    // Until the plan starts, the mouse is yours.
    watch.giveMouse()
    guard let said = rest.isEmpty ? question("What should I do?") : rest.joined(separator: " ") else { return print("Nothing to do.") }
    do {
        let planner = Planner(brain: try await brain(), guide: .chat)
        let hands = AppHands(.practice, at: practiceApp, stop: signal)
        try await hands.open("Chat")
        let screen = try await hands.look()
        var exchanges: [Planner.Exchange] = []
        while true {
            let sent = planner.request(said, exchanges: exchanges, on: screen)
            try sent.description.write(to: lastSent, atomically: true, encoding: .utf8)
            print("  Asking \(planner.brain.name)...")
            let start = ContinuousClock.now
            let (reply, answer) = try await planner.ask(sent)
            let seconds = (Double((ContinuousClock.now - start) / .milliseconds(1)) / 1000).formatted(.number.precision(.fractionLength(1)))
            print("  Answered in \(seconds) s. \(answer.tokensIn) tokens in, \(answer.tokensOut) out. To see all that was sent: ./friday sent\n")
            if let why = signal.why { return print("✋ You stopped me: \(why). Nothing was done.") }
            switch reply {
            case .cannot(let why): return print("I can't do that: \(why)")
            case .need(let missing):
                guard exchanges.count < 2, let more = question(missing) else { return print("Then I'll leave it. Nothing was done.") }
                exchanges.append(.init(question: missing, answer: more))
            case .plan(let plan):
                print("The plan:")
                for line in plan.lines { print("    \(line.step)") }
                print("")
                // What you answered counts as your words too. The AI's question doesn't.
                let yours = ([said] + exchanges.map(\.answer)).joined(separator: "\n")
                watch.takeMouse()
                _ = await run(plan, permit: Permit(yourWords: yours, plan: plan, app: "Chat"))
                return
            }
        }
    } catch let why as PlanRefused { print("The AI's plan isn't one I can follow, so nothing was done:\n\(why)") } catch is CancellationError {
        print("✋ You stopped me: \(signal.why ?? "stopped"). Nothing was done.")
    } catch { print("Nothing was done: \(error)") }
}

func look() async {
    do {
        let hands = AppHands(.practice, at: practiceApp, stop: StopSignal())
        try await hands.open("Chat")
        let start = ContinuousClock.now
        let screen = try await hands.look()
        print("This is how Friday sees the practice window:\n")
        print(screen)
        print("\nRead in \((ContinuousClock.now - start).formatted(.units(allowed: [.milliseconds]))).")
    } catch { print("I couldn't read it: \(error)") }
}

if command == "allow" {
    allow()
    exit(0)
}
if command == "brain" {
    await chooseBrain()
    exit(0)
}
if command == "sent" {
    if let sent = try? String(contentsOf: lastSent, encoding: .utf8) {
        print(sent)
        print("That is all Friday sent. Claude Code adds a few hundred tokens of its own, which Friday can't show.")
    } else { print("Nothing has been sent yet.") }
    exit(0)
}
guard isAllowed() else {
    print("Friday can't read or press anything yet. First run: ./friday allow")
    exit(1)
}
if command != "look", AppCount.App(rawValue: command) == nil, !watch.start() {
    print("I can't see the Esc key, so you couldn't stop me. I won't start.")
    exit(1)
}
switch command {
case "look": await look()
case "do": await doWhatYouSaid()
case "whatsapp", "notes":
    do {
        guard let app = AppCount.App(rawValue: command) else { break }
        print("Counting what is in the \(command) window. Nothing is pressed, and only numbers are shown.\n")
        // Its window may be closed or on another desktop. You bring it up; Friday doesn't.
        if (try? AppCount.of(app)) == nil {
            print("I can't see its window. Click \(command) in the Dock now. I'll wait up to 30 seconds.\n")
            for _ in 0..<60 where (try? AppCount.of(app)) == nil { usleep(500_000) }
        }
        print(try AppCount.of(app))
    } catch { print("I couldn't read it: \(error)") }
case "esc":
    // Does nothing but wait, so there is no rush.
    watch.giveMouse()
    print("Press Esc twice now. I'm only waiting, for up to 30 seconds.")
    for _ in 0..<300 where signal.why == nil { usleep(100_000) }
    print(signal.why.map { "\n✋ It works: \($0)." } ?? "\n✗ I didn't see Esc twice.")
case "message": _ = await run("message-maya")
case "send": _ = await run("send-maya")
case "ten":
    var passed = 0
    for turn in 1...10 {
        guard await run("message-maya", quiet: true) else { break }
        passed = turn
        print("  ✓ run \(turn)")
    }
    print("\n\(passed) of 10 runs worked.")
default: print("I don't know \"\(command)\". Run ./friday to see what there is.")
}
exit(0)
