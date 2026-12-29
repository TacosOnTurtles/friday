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

do {
    let plan = try Plan(reading: String(contentsOfFile: words[0], encoding: .utf8))
    let app = try scene.makeApp()
    print("PRETEND APP: \(scene.about).\n")

    let result = await Runner().run(plan, permit: Permit(app: "Chat", people: ["Maya"], actions: [.press, .type]), in: app, report: { line, proof in
        print("  ✓ \(line.number). \(line.step)\n       \(proof)")
    })

    switch result {
    case .done(let summary): print("\nDone: \(summary)")
    case .refused(let problems): print("\n✗ Refused: \(problems)")
    case .stopped(let stop): print("\n✗ \(stop)")
    }
    print("\nThe pretend screen now:\n")
    print(app.screen.description.split(separator: "\n").map { "    \($0)" }.joined(separator: "\n"))
    print("\nMessages sent: \(app.sent.count)")
    if case .stopped = result { exit(1) }
} catch {
    print("The plan was refused:\n\(error)")
    exit(2)
}
