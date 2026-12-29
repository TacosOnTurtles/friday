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
        // Friday itself. For now it works in the practice window only.
        .executableTarget(name: "friday-app", dependencies: ["FridayCore", "MacHands"]),
        .testTarget(name: "FridayCoreTests", dependencies: ["FridayCore", "PretendApps"], exclude: ["FreefallCases"]),
        .testTarget(name: "MacHandsTests", dependencies: ["FridayCore", "MacHands"]),
        .testTarget(name: "PretendAppsTests", dependencies: ["FridayCore", "PretendApps"]),
    ]
)
