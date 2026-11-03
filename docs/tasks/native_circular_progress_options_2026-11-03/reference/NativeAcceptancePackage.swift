// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "NativelyProgressAcceptance", platforms: [.iOS(.v16)], products: [.library(name: "NativelyIos", targets: ["NativelyIos"])], targets: [.target(name: "NativelyIos", path: "Sources/NativelyIos"), .testTarget(name: "ProgressTests", dependencies: ["NativelyIos"], path: "Tests")])
