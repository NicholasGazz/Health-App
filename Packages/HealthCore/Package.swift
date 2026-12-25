// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HealthCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "HealthCore", targets: ["HealthCore"]),
        .library(name: "AppState", targets: ["AppState"]),
        .library(name: "AppleHealth", targets: ["AppleHealth"]),
    ],
    targets: [
        // Every calculation. No Apple-only frameworks, so it builds and tests on any computer.
        .target(name: "HealthCore", resources: [.process("Resources")]),
        // What the screens show and what a tap does, with no interface code.
        .target(name: "AppState", dependencies: ["HealthCore"]),
        // HealthKit and SwiftData adapters. Empty except on Apple platforms.
        .target(name: "AppleHealth", dependencies: ["HealthCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
        // Measures how often each trend rule is wrong on invented data.
        .executableTarget(name: "trend-check", dependencies: ["HealthCore"]),
        .testTarget(name: "HealthCoreTests", dependencies: ["HealthCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "AppStateTests", dependencies: ["AppState"]),
    ]
)
