// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Exotic",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "ExoticCore", targets: ["ExoticCore"]),
        .executable(name: "ExoticApp", targets: ["ExoticApp"]),
        .executable(name: "exotic", targets: ["ExoticCLI"])
    ],
    targets: [
        .target(
            name: "ExoticCore",
            path: "Sources/ExoticCore",
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny")
            ],
            linkerSettings: [
                .linkedFramework("Metal"),
                .linkedFramework("MetalFX"),
                .linkedFramework("Virtualization"),
                .linkedFramework("AppKit")
            ]
        ),
        .executableTarget(
            name: "ExoticApp",
            dependencies: ["ExoticCore"],
            path: "Sources/Exotic",
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Charts")
            ]
        ),
        .executableTarget(
            name: "ExoticCLI",
            dependencies: ["ExoticCore"],
            path: "Sources/ExoticCLI",
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny")
            ]
        ),
        .testTarget(
            name: "ExoticTests",
            dependencies: ["ExoticCore"],
            path: "Tests/ExoticTests"
        )
    ]
)
