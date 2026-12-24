#!/bin/sh
# Builds an app for an iPad simulator, or with SIMULATOR_FAMILY=iPhone an iPhone one, installs it and starts it.
# Run it from the app's root folder; paths are taken from there (#86):
#
#   .build/checkouts/tabletop-kit/scripts/run-ipad-simulator.sh <project> <scheme> [xcodebuild args...]
#
# for example `… ios/Mapsmith.xcodeproj Mapsmith-iPad CODE_SIGNING_ALLOWED=NO`. What follows the scheme goes to
# `xcodebuild build` as is. An unsigned build has no App Group and no iCloud entitlement: pass
# TABLESIDE_SYNC_CONTAINER= when the app would otherwise name a container, which CloudKit stops it from opening.
# The app's name and bundle identifier come from the scheme's build settings. Checks that the app's generated files
# are there belong in the app's Makefile, before this runs.
#
# It chooses the same simulator as run-ipad-uitests.sh (simulator-choice.sh), but uses it as it is, not a copy.
#
# IPAD_SIMULATOR    name of the simulator to use, of either family (default: a SIMULATOR_FAMILY device on the newest
#                   iOS installed: the iPad (A16) if there is one, and an iPad mini only where there is no other iPad;
#                   one you gave a name of its own comes last of all)
# SIMULATOR_FAMILY  iPad (the default) or iPhone; DEVICE_KIND, Turnkeeper's older name for it, is read too
# DERIVED_DATA      xcodebuild's derived data folder (default: ios/build)
set -eu
# shellcheck source=scripts/simulator-choice.sh
. "$(dirname "$0")/simulator-choice.sh"

main() {
    [ "$#" -ge 2 ] || { echo "Usage: run-ipad-simulator.sh <project> <scheme> [xcodebuild args...]" >&2; exit 2; }
    PROJECT="$1" SCHEME="$2"
    shift 2
    FAMILY="${SIMULATOR_FAMILY:-${DEVICE_KIND:-iPad}}"
    case "$FAMILY" in iPad | iPhone) ;; *) fail "SIMULATOR_FAMILY must be iPad or iPhone, not \"$FAMILY\"." ;; esac
    DERIVED_DATA="${DERIVED_DATA:-ios/build}"
    CHOSEN="$(chosen_simulator)"
    [ -n "$CHOSEN" ] || fail "no ${IPAD_SIMULATOR:-$FAMILY} simulator is installed."
    DEVICE="${CHOSEN%% *}"
    echo "Starting the app on ${CHOSEN#* }..."
    set -- -project "$PROJECT" -scheme "$SCHEME" -destination "platform=iOS Simulator,id=$DEVICE" \
        -derivedDataPath "$DERIVED_DATA" "$@"
    build "$@"
    SETTINGS="$(xcodebuild "$@" -showBuildSettings 2>/dev/null)" || fail "the build settings can't be read."
    APP="$(setting TARGET_BUILD_DIR)/$(setting WRAPPER_NAME)"
    BUNDLE_ID="$(setting PRODUCT_BUNDLE_IDENTIFIER)"
    [ -d "$APP" ] || fail "the build did not produce $APP."
    xcrun simctl boot "$DEVICE" 2>/dev/null || true
    # Xcode 27 shows simulators in Device Hub; earlier versions in the Simulator app.
    open -b com.apple.dt.Devices 2>/dev/null || open -a Simulator
    xcrun simctl install "$DEVICE" "$APP"
    xcrun simctl launch "$DEVICE" "$BUNDLE_ID"
}

fail() {
    echo "Starting the simulator failed: $1" >&2
    exit 1
}

# A failed build must stop here: the app left by an earlier build would be installed and started instead.
build() {
    BUILD_LOG="$(mktemp)"
    trap 'rm -f "$BUILD_LOG"' EXIT
    if ! xcodebuild "$@" build >"$BUILD_LOG" 2>&1; then
        grep -E 'error:' "$BUILD_LOG" >&2 || tail -n 20 "$BUILD_LOG" >&2
        fail "the build failed."
    fi
    tail -n 3 "$BUILD_LOG"
}

# The value of build setting $1 in SETTINGS: the app target's, which xcodebuild lists first.
setting() {
    printf '%s\n' "$SETTINGS" | sed -n "s/^ *$1 = //p" | head -n 1
}

main "$@"
