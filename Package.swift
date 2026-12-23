// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "D3NoMoreHelper",
    platforms: [.macOS(.v14)],
    targets: [
        // Platform-light logic: settings, key names, scheduling, click guard.
        .target(name: "HelperCore"),
        // The menu bar / window app.
        .executableTarget(name: "D3NoMoreHelper", dependencies: ["HelperCore"]),
        .testTarget(name: "HelperCoreTests", dependencies: ["HelperCore"]),
    ]
)
