// Runs a plan in the pretend chat app and prints each step with its proof.
// Nothing here touches a real app.

import Foundation
import FridayCore
import PretendApps

let words = Array(CommandLine.arguments.dropFirst())
guard words.count == 2, let scene = Scene(rawValue: words[1]) else {
    print("Which situation?\n")
    for scene in Scene.allCases {
        let name = scene.rawValue.padding(toLength: 10, withPad: " ", startingAt: 0)
        print("  ./practice \(name) \(scene.about)")
    }
    exit(2)
}

/// Asks in the Terminal. Only "y" or "yes" is a yes. No answer in 30 seconds is a no.
func ask(_ question: Question) -> Bool {
    print("\n  ? \(question)\n    Type y for yes. Anything else is no: ", terminator: "")
    fflush(stdout)
    var input = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
    let answer = poll(&input, 1, 30_000) > 0 ? readLine()?.lowercased() : nil
    print("")
    return answer == "y" || answer == "yes"
}

do {
    let plan = try Plan(reading: String(contentsOfFile: "\(words[0])/\(scene.plan).txt", encoding: .utf8))
    let app = try scene.makeApp()
    print("PRETEND APP: \(scene.about).\n")

    let result = await Runner().run(plan, permit: scene.permit, in: app, agree: ask) { line, proof in
        print("  ✓ \(line.number). \(line.step)\n       \(proof)")
    }

    switch result {
    case .done(let summary): print("\nDone: \(summary)")
    case .paused: break
    case .refused(let why): print("✗ Refused. The plan never started:\n\(why)")
    case .stopped(let stop): print("\n✗ \(stop)")
    }
    print("\nThe pretend screen now:\n")
    print(app.screen.description.split(separator: "\n").map { "    \($0)" }.joined(separator: "\n"))
    print("\nMessages sent: \(app.sent.count)")
    guard case .done = result else { exit(1) }
} catch {
    print("The plan was refused:\n\(error)")
    exit(2)
}
