// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Bento",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .target(
            name: "BentoCore",
            path: "Sources/BentoCore"
        ),
        .executableTarget(
            name: "Bento",
            dependencies: ["BentoCore"],
            path: "Sources/Bento"
        ),
        .testTarget(
            name: "BentoTests",
            dependencies: ["BentoCore"],
            path: "Tests/BentoTests"
        )
    ]
)
