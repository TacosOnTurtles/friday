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
        .testTarget(name: "FridayCoreTests", dependencies: ["FridayCore"]),
    ]
)
