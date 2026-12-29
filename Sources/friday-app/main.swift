// Friday with real hands, in the practice window only.
// Start it with ./friday, so that the Mac asks about Friday and not about the Terminal.

import AppKit
import FridayCore
import MacHands
import Synchronization

setvbuf(stdout, nil, _IOLBF, 0)
let words = Array(CommandLine.arguments.dropFirst())
guard words.count >= 3, let shell = pid_t(words[0]) else {
    print("Start Friday with ./friday")
    exit(2)
}
let practiceApp = URL(filePath: words[1])
let plans = words[2]
let command = words.dropFirst(3).first ?? ""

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
