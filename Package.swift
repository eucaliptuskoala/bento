// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Bento",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.10.1")
    ],
    targets: [
        .target(
            name: "BentoCore",
            path: "Sources/BentoCore"
        ),
        .executableTarget(
            name: "Bento",
            dependencies: [
                "BentoCore",
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/Bento",
            linkerSettings: [
                .linkedFramework("ServiceManagement"),
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
            ]
        ),
        .testTarget(
            name: "BentoTests",
            dependencies: ["BentoCore"],
            path: "Tests/BentoTests"
        )
    ]
)
