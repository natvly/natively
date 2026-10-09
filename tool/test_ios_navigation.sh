#!/usr/bin/env bash
set -euo pipefail

# Exercise the production UIKit sources without compiling unrelated macOS-only
# shim tests. The package links repository files; it contains no alternate host.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
: "${IOS_SIMULATOR_ID:?Set IOS_SIMULATOR_ID to an available iOS simulator UUID}"
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/natively-navigation-tests.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
mkdir -p "$TEST_DIR/Sources" "$TEST_DIR/Tests"
ln -s "$REPO_ROOT/native/ios/Sources/NativelyIos" "$TEST_DIR/Sources/NativelyIos"
for source in NavigationPageTests NavigationTransactionTests NavigationWireTests; do
  ln -s "$REPO_ROOT/native/ios/Tests/NativelyIosTests/$source.swift" "$TEST_DIR/Tests/$source.swift"
done
cat > "$TEST_DIR/Package.swift" <<'SWIFT'
// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "NativelyNavigationIntegration",
    platforms: [.iOS(.v16)],
    products: [.library(name: "NativelyIos", targets: ["NativelyIos"])],
    targets: [
        .target(name: "NativelyIos", path: "Sources/NativelyIos"),
        .testTarget(name: "NavigationIntegrationTests", dependencies: ["NativelyIos"], path: "Tests"),
    ]
)
SWIFT
cd "$TEST_DIR"
xcodebuild test -scheme NativelyNavigationIntegration \
  -destination "platform=iOS Simulator,id=$IOS_SIMULATOR_ID" "$@"
