// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Friday",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "FridayCore", targets: ["FridayCore"]),
    ],
    targets: [
        .target(name: "FridayCore"),
        // Made-up apps to practise on. Never part of Friday itself.
        .target(name: "PretendApps", dependencies: ["FridayCore"]),
        .executableTarget(name: "practice", dependencies: ["FridayCore", "PretendApps"]),
        // Reads and presses real windows. Mac only.
        .target(name: "MacHands", dependencies: ["FridayCore"]),
        .executableTarget(name: "practice-window", dependencies: ["FridayCore", "MacHands", "PretendApps"]),
        // Does what you said, start to end.
        .target(name: "FridayEngine", dependencies: ["FridayCore", "MacHands"]),
        .testTarget(name: "FridayEngineTests", dependencies: ["FridayEngine", "FridayCore", "MacHands"]),
        // The ways to reach an AI.
        .target(name: "Brains", dependencies: ["FridayCore"]),
        // Scores the planner on 20 requests, in the pretend app.
        .executableTarget(name: "measure", dependencies: ["FridayCore", "PretendApps", "Brains"]),
        // Friday itself. For now it works in the practice window only.
        .executableTarget(name: "friday-app", dependencies: ["FridayCore", "MacHands", "Brains"]),
        // The star and its bar. SwiftUI only, so an iPhone app can use it too.
        .target(name: "StarUI"),
        // Shows the bar with a made-up story. Not connected to Friday.
        .executableTarget(name: "star-demo", dependencies: ["StarUI"]),
        .testTarget(name: "FridayCoreTests", dependencies: ["FridayCore", "PretendApps"], exclude: ["FreefallCases"]),
        .testTarget(name: "BrainsTests", dependencies: ["FridayCore", "Brains"]),
        .testTarget(name: "MacHandsTests", dependencies: ["FridayCore", "MacHands"]),
        .testTarget(name: "StarUITests", dependencies: ["StarUI"]),
        .testTarget(name: "PretendAppsTests", dependencies: ["FridayCore", "PretendApps"]),
    ]
)
