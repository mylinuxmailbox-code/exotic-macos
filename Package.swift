// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Exotic",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Exotic", targets: ["Exotic"])
    ],
    targets: [
        .executableTarget(
            name: "Exotic",
            path: "Sources/Exotic",
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny")
            ],
            linkerSettings: [
                .linkedFramework("Metal"),
                .linkedFramework("MetalFX"),
                .linkedFramework("Virtualization"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Charts")
            ]
        ),
        .testTarget(
            name: "ExoticTests",
            dependencies: ["Exotic"],
            path: "Tests/ExoticTests"
        )
    ]
)
