// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "KludgeSmith",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "KludgeSmith", targets: ["KludgeSmith"]),
        .library(name: "S98Kit", targets: ["S98Kit"]),
    ],
    dependencies: [
        // In-app updates from GitHub Releases (signed appcast, one-click install).
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0"),
    ],
    targets: [
        // Device protocol, HID transport and data models. No UI.
        .target(
            name: "S98Kit",
            resources: [.copy("Resources/s98_layout.json")],
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        // The SwiftUI app (window + menu bar).
        .executableTarget(
            name: "KludgeSmith",
            dependencies: ["S98Kit", .product(name: "Sparkle", package: "Sparkle")]
        ),
        .testTarget(
            name: "S98KitTests",
            dependencies: ["S98Kit"]
        ),
    ]
)
