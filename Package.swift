// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MacoreCLI",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "macore", targets: ["MacoreCLI"]),
        .library(name: "MacoreCore", targets: ["MacoreCore"]),
        .library(name: "MacoreServices", targets: ["MacoreServices"]),
        .library(name: "MacoreMCP", targets: ["MacoreMCP"]),
        .library(name: "MacoreFoundation", targets: ["MacoreFoundation"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.5.0"),
        .package(url: "https://github.com/apple/swift-testing.git", exact: "0.99.0"),
    ],
    targets: [
        // Layer 1: Foundation
        .target(
            name: "MacoreFoundation",
            dependencies: [],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        // Layer 2: Core (Domain + Handlers)
        .target(
            name: "MacoreCore",
            dependencies: ["MacoreFoundation"],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        // Layer 3: Services (Apple framework adapters)
        .target(
            name: "MacoreServices",
            dependencies: ["MacoreCore", "MacoreFoundation"],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        // MCP Server
        .target(
            name: "MacoreMCP",
            dependencies: ["MacoreCore", "MacoreServices", "MacoreFoundation"],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        // Layer 4: CLI Entry Point
        .executableTarget(
            name: "MacoreCLI",
            dependencies: [
                "MacoreCore",
                "MacoreServices",
                "MacoreMCP",
                "MacoreFoundation",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        // Tests
        .testTarget(
            name: "MacoreFoundationTests",
            dependencies: [
                "MacoreFoundation",
                .product(name: "Testing", package: "swift-testing"),
            ],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        .testTarget(
            name: "MacoreCoreTests",
            dependencies: [
                "MacoreCore",
                "MacoreFoundation",
                .product(name: "Testing", package: "swift-testing"),
            ],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        .testTarget(
            name: "MacoreServicesTests",
            dependencies: [
                "MacoreServices",
                "MacoreCore",
                .product(name: "Testing", package: "swift-testing"),
            ],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        .testTarget(
            name: "MacoreMCPTests",
            dependencies: [
                "MacoreMCP",
                "MacoreCore",
                .product(name: "Testing", package: "swift-testing"),
            ],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        .testTarget(
            name: "MacoreCLITests",
            dependencies: [
                "MacoreCLI",
                .product(name: "Testing", package: "swift-testing"),
            ],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
    ]
)
