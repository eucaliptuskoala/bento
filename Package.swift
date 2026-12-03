// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Bento",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "Bento",
            path: "Sources/Bento"
        )
    ]
)
