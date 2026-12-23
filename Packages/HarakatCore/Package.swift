// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "HarakatCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "HarakatCore", targets: ["HarakatCore"]),
    ],
    targets: [
        .target(
            name: "HarakatCore",
            resources: [.process("Resources")],
            swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]
        ),
        .testTarget(
            name: "HarakatCoreTests",
            dependencies: ["HarakatCore"],
            swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]
        ),
    ]
)
