// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LyricFlow",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "LyricFlow", targets: ["LyricFlow"])
    ],
    targets: [
        .executableTarget(name: "LyricFlow"),
        .testTarget(name: "LyricFlowTests", dependencies: ["LyricFlow"])
    ]
)
