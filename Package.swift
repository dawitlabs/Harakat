// swift-tools-version: 6.2

import PackageDescription

let appSettings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]
let linking: [LinkerSetting] = [
    .unsafeFlags(["-platform_version", "ios", "17.0", "27.1"].flatMap { ["-Xlinker", $0] }),
]
// iOS starts a widget from its own entry point, so without this the linker drops the widget as unused code.
let keepsEntry: [LinkerSetting] = [.unsafeFlags(["-Xlinker", "-u", "-Xlinker", "_main"])]
let core = Target.Dependency.product(name: "HarakatCore", package: "HarakatCore")

let package = Package(
    name: "Harakat",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "Harakat", targets: ["Harakat"]),
        .library(name: "HarakatWidget", targets: ["HarakatWidget"]),
    ],
    dependencies: [.package(path: "Packages/HarakatCore")],
    targets: [
        .target(name: "HarakatShared", dependencies: [core], swiftSettings: appSettings),
        .target(name: "Harakat", dependencies: [core, "HarakatShared"], swiftSettings: appSettings, linkerSettings: linking),
        .target(name: "HarakatWidget", dependencies: [core, "HarakatShared"], swiftSettings: appSettings, linkerSettings: linking + keepsEntry),
    ]
)
