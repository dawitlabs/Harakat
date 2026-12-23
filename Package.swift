// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Harakat",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "Harakat",
            targets: ["Harakat"]
        ),
    ],
    dependencies: [.package(path: "Packages/HarakatCore")],
    targets: [
        .target(
            name: "Harakat",
            dependencies: [.product(name: "HarakatCore", package: "HarakatCore")],
            swiftSettings: [
                .defaultIsolation(MainActor.self),
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            ]
        ),
    ]
)
