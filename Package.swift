// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "NinetyEight",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "S98Kit", targets: ["S98Kit"]),
    ],
    targets: [
        // Device protocol, HID transport and data models. No UI.
        .target(
            name: "S98Kit",
            resources: [.copy("Resources/s98_layout.json")],
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        .testTarget(
            name: "S98KitTests",
            dependencies: ["S98Kit"]
        ),
    ]
)
