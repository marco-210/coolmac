// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacFanController",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "MacFanController",
            targets: ["MacFanController"]
        ),
        .executable(
            name: "MacFanHelper",
            targets: ["MacFanHelper"]
        )
    ],
    targets: [
        .executableTarget(
            name: "MacFanController",
            path: "Sources/MacFanController",
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency=minimal")
            ]
        ),
        .executableTarget(
            name: "MacFanHelper",
            path: "Sources/MacFanHelper"
        ),
        .testTarget(
            name: "MacFanControllerTests",
            dependencies: ["MacFanController"],
            path: "Tests/MacFanControllerTests"
        )
    ]
)
