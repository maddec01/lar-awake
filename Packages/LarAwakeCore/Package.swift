// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "LarAwakeCore",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "LarAwakeCore",
            targets: ["LarAwakeCore"]
        ),
    ],
    targets: [
        .target(
            name: "LarAwakeCore"
        ),
        .testTarget(
            name: "LarAwakeCoreTests",
            dependencies: ["LarAwakeCore"]
        ),
    ]
)
