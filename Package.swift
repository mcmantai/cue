// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "cue",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "cue", targets: ["CueApp"])],
    targets: [
        // What Cue does, without a window: finding apps, the settings, and what each key and click means.
        .target(name: "CueCore"),
        // The window and everything asked of macOS.
        .executableTarget(name: "CueApp", dependencies: ["CueCore"], swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "CueTests", dependencies: ["CueCore", "CueApp"]),
    ]
)
