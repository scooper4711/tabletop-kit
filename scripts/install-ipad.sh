#!/bin/sh
# Builds an app, installs it on a connected iPad, or with DEVICE_KIND=iPhone an iPhone, and starts it.
# Run it from the app's root folder; paths are taken from there (#86):
#
#   .build/checkouts/tabletop-kit/scripts/install-ipad.sh <project> <scheme> [xcodebuild args...]
#
# for example `… ios/Pluck.xcodeproj Pluck-iPad`. What follows the scheme goes to `xcodebuild build` as is.
# The device must be connected by cable or on the same network, unlocked, with Developer Mode on. The app's
# developer team comes from its own signing settings (ios/Local.xcconfig in the apps). The app's name and bundle
# identifier come from the scheme's build settings, and its version and build number from the app's own
# scripts/version.sh, which the scheme's build pre-action runs: this script depends on the app having one. Checks that
# the app's generated files are there belong in the app's Makefile, before this runs.
#
# IPAD          name of the device to install on (default: the first connected device of DEVICE_KIND)
# DEVICE_KIND   iPad (the default) or iPhone; SIMULATOR_FAMILY is read too
# IPAD_LAUNCH   "no" to leave the app closed after installing, as a scheduled reinstall does
# DERIVED_DATA  xcodebuild's derived data folder (default: ios/build)
set -eu

main() {
    [ "$#" -ge 2 ] || { echo "Usage: install-ipad.sh <project> <scheme> [xcodebuild args...]" >&2; exit 2; }
    PROJECT="$1" SCHEME="$2"
    shift 2
    KIND="${DEVICE_KIND:-${SIMULATOR_FAMILY:-iPad}}"
    case "$KIND" in iPad | iPhone) ;; *) fail "DEVICE_KIND must be iPad or iPhone, not \"$KIND\"." ;; esac
    DEVICES="$(mktemp)" BUILD_LOG="$(mktemp)"
    trap 'rm -f "$DEVICES" "$BUILD_LOG"' EXIT
    xcrun devicectl list devices --json-output "$DEVICES" >/dev/null
    IPAD="${IPAD:-$(connected_device)}"
    [ -n "$IPAD" ] || fail "no $KIND is connected."
    set -- -project "$PROJECT" -scheme "$SCHEME" -destination 'generic/platform=iOS' \
        -derivedDataPath "${DERIVED_DATA:-ios/build}" "$@"
    build "$@"
    SETTINGS="$(xcodebuild "$@" -showBuildSettings 2>/dev/null)" || fail "the build settings can't be read."
    APP="$(setting TARGET_BUILD_DIR)/$(setting WRAPPER_NAME)"
    [ -d "$APP" ] || fail "the build did not produce $APP."
    xcrun devicectl device install app --device "$IPAD" "$APP" >/dev/null
    echo "Installed on $IPAD."
    [ "${IPAD_LAUNCH:-yes}" = no ] || launch "$(setting PRODUCT_BUNDLE_IDENTIFIER)"
}

fail() {
    echo "Installing failed: $1" >&2
    exit 1
}

# The name of the first connected device of KIND, or nothing.
connected_device() {
    /usr/bin/python3 - "$DEVICES" "$KIND" <<'PYTHON'
import json
import sys

devices = json.load(open(sys.argv[1]))["result"]["devices"]
names = [
    device["deviceProperties"]["name"] for device in devices
    if device.get("hardwareProperties", {}).get("deviceType") == sys.argv[2]
    and device.get("connectionProperties", {}).get("tunnelState") != "unavailable"
]
print(names[0] if names else "")
PYTHON
}

# A failed build must stop here: the app left by an earlier build would install with its old signature.
build() {
    echo "Building for ${IPAD}..."
    if ! xcodebuild "$@" -allowProvisioningUpdates build >"$BUILD_LOG" 2>&1; then
        grep -E 'error:' "$BUILD_LOG" >&2 || tail -n 20 "$BUILD_LOG" >&2
        fail "the build failed."
    fi
    grep -E 'warning: .*[Pp]rovision|BUILD' "$BUILD_LOG" || true
}

launch() {
    if LAUNCH="$(xcrun devicectl device process launch --device "$IPAD" "$1" 2>&1)"; then
        echo "Started the app."
    elif echo "$LAUNCH" | grep -q "not been explicitly trusted"; then
        cat >&2 <<MESSAGE
Starting the app failed: the $KIND does not trust your developer profile yet.
On the $KIND open Settings > General > VPN & Device Management, tap your Apple ID
under Developer App and tap Trust. Then open the app from the Home Screen.
MESSAGE
        exit 1
    else
        echo "Starting the app failed:" >&2
        echo "$LAUNCH" | tail -n 5 >&2
        exit 1
    fi
}

# The value of build setting $1 in SETTINGS: the app target's, which xcodebuild lists first.
setting() {
    printf '%s\n' "$SETTINGS" | sed -n "s/^ *$1 = //p" | head -n 1
}

main "$@"
