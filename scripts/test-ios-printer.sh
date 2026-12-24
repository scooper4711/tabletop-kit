#!/bin/bash
# Runs ActualSizePrinterTests on an iOS simulator, which CI doesn't do. The kit's other test targets don't build for
# iOS, so this puts TablesideShared and that one test file into a small package of their own.
#   scripts/test-ios-printer.sh <simulator's ID>
set -euo pipefail

simulator="${1:?usage: scripts/test-ios-printer.sh <simulator ID, from xcrun simctl list devices>}"
root="$(cd "$(dirname "$0")/.." && pwd)"
package="$(mktemp -d)"
trap 'rm -rf "$package"' EXIT

mkdir -p "$package/Sources" "$package/Tests/PrinterTests"
ln -s "$root/Sources/TablesideShared" "$package/Sources/TablesideShared"
ln -s "$root/Tests/TablesideSharedTests/ActualSizePrinterTests.swift" "$package/Tests/PrinterTests/"
cat > "$package/Package.swift" <<'SWIFT'
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PrinterCheck",
    platforms: [.iOS(.v18)],
    products: [.library(name: "PrinterCheck", targets: ["TablesideShared"])],
    targets: [
        .target(name: "TablesideShared"),
        .testTarget(name: "PrinterTests", dependencies: ["TablesideShared"])
    ]
)
SWIFT

cd "$package"
xcodebuild test -scheme PrinterCheck -destination "platform=iOS Simulator,id=$simulator" -derivedDataPath build
