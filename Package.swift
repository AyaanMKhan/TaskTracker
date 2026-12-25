// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TaskTracker",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "TaskCore"),
        .executableTarget(name: "TaskTracker", dependencies: ["TaskCore"]),
        .testTarget(name: "TaskCoreTests", dependencies: ["TaskCore"]),
    ],
    swiftLanguageModes: [.v5]
)
