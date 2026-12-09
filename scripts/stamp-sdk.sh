#!/usr/bin/env bash
# Writes the version of the SDK a Mac binary was built with into the binary, where the build left something else.
# Specified in docs/specs/appstore-build (R2.7); from chronicle-keeper's own copy (tabletop-kit#109).
#
# Swift Build, the default build engine of `swift build` from Xcode 27 on, writes the deployment target where the
# SDK's version belongs. macOS reads that number to choose how an app looks: an app that says 15.0 gets the look from
# before the current design (a flat toolbar whose buttons stay dimmed after the app comes to the front, grayer
# backgrounds, gray text). App Store Connect reads it too. Xcode and the older engine write the SDK's version, and a
# binary that already says it is left alone.
#
# Usage: stamp-sdk.sh <binary>...   (before signing: the change invalidates a signature)
set -euo pipefail

fail() { echo "stamp-sdk: $*" >&2; exit 1; }

[[ $# -gt 0 ]] || fail "name at least one binary"
SDK="$(xcrun --sdk macosx --show-sdk-version)"

# Prints the binary's minimum system; vtool sets one for all architectures, so they must agree.
minimum_system() {
    xcrun vtool -show-build "$1" 2>/dev/null | awk '$1 == "minos" { print $2 }' | sort -u
}

# Prints each architecture's SDK mark that isn't the SDK's, one per line.
other_marks() {
    xcrun vtool -show-build "$1" 2>/dev/null | awk -v sdk="$SDK" '$1 == "sdk" && $2 != sdk { print $2 }'
}

stamp() {
    local binary="$1" minimum others
    minimum="$(minimum_system "$binary")"
    [[ -n "$minimum" ]] || fail "$binary has no build version"
    [[ "$minimum" != *$'\n'* ]] || fail "$binary's architectures need different systems (${minimum//$'\n'/, })"
    others="$(other_marks "$binary" | sort -u | tr '\n' ' ')"
    if [[ -z "$others" ]]; then
        echo "SDK $SDK is already stamped on $(basename "$binary")."
        return
    fi
    # vtool warns that the signature will be invalid, which is expected here: the app is signed afterward.
    xcrun vtool -set-build-version macos "$minimum" "$SDK" -replace -output "$binary.stamped" "$binary" 2>/dev/null \
        || fail "vtool couldn't rewrite $binary"
    mv "$binary.stamped" "$binary"
    [[ -z "$(other_marks "$binary")" ]] || fail "$binary still names another SDK after stamping"
    echo "Stamped SDK $SDK on $(basename "$binary"), which said ${others% }."
}

for binary in "$@"; do
    stamp "$binary"
done
