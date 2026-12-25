// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HealthCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "HealthCore", targets: ["HealthCore"]),
        .library(name: "AppleHealth", targets: ["AppleHealth"]),
    ],
    targets: [
        // Every calculation. No Apple-only frameworks, so it builds and tests on any computer.
        .target(name: "HealthCore", resources: [.process("Resources")]),
        // HealthKit and SwiftData adapters. Empty except on Apple platforms.
        .target(name: "AppleHealth", dependencies: ["HealthCore"]),
        // Measures how often each trend rule is wrong on invented data.
        .executableTarget(name: "trend-check", dependencies: ["HealthCore"]),
        .testTarget(name: "HealthCoreTests", dependencies: ["HealthCore"], resources: [.copy("Fixtures")]),
    ]
)
