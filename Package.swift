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
            ],
            linkerSettings: [
                .unsafeFlags(["-platform_version", "ios", "17.0", "27.1"].flatMap { ["-Xlinker", $0] }),
            ]
        ),
    ]
)
