// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NativelyIos",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(
            name: "NativelyIos",
            type: .dynamic,
            targets: ["NativelyIos"]
        ),
    ],
    targets: [
        .target(
            name: "NativelyIos",
            path: "Sources/NativelyIos"
        ),
        .testTarget(
            name: "NativelyIosTests",
            dependencies: ["NativelyIos"],
            path: "Tests/NativelyIosTests"
        ),
    ]
)
