#!/usr/bin/env bash
# check() evals its quoted expression, so the variables in it are used, and expand, there.
# shellcheck disable=SC2016,SC2034
# Checks run-ipad-simulator.sh and install-ipad.sh against stand-ins for xcrun, xcodebuild and open, so no simulator
# is booted and no device is touched (#86). Both run from a stand-in app folder outside the kit, as an app runs them.
set -euo pipefail
cd "$(dirname "$0")/.."
SIMULATOR="$PWD/scripts/run-ipad-simulator.sh" INSTALL="$PWD/scripts/install-ipad.sh"
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
CALLS="$DIR/calls"
check() { if ! eval "$2"; then echo "FAIL: $1" >&2; echo "$OUTPUT" >&2; cat "$CALLS" >&2 2>/dev/null || true; exit 1; fi; }
called() { grep -qF -- "$1" "$CALLS"; }
mkdir -p "$DIR/bin" "$DIR/app" "$DIR/products/Demo.app"
cat > "$DIR/bin/xcrun" <<'STUB'
#!/bin/sh
echo "xcrun $* (in $PWD)" >> "$CALLS"
case "$1 $2" in
    "simctl list") cat "$SIMULATORS" ;;
    "devicectl list") cp "$PHONES" "$5" ;;
    "devicectl device")
        [ "$3" = process ] && [ -n "${UNTRUSTED:-}" ] && { echo "has not been explicitly trusted" >&2; exit 1; } ;;
esac
exit 0
STUB
cat > "$DIR/bin/xcodebuild" <<'STUB'
#!/bin/sh
echo "xcodebuild $* (in $PWD)" >> "$CALLS"
case " $* " in
    *" -showBuildSettings "*)
        printf '    TARGET_BUILD_DIR = %s\n    WRAPPER_NAME = Demo.app\n' "$PRODUCTS"
        printf '    PRODUCT_BUNDLE_IDENTIFIER = com.example.Demo\n    TARGET_BUILD_DIR = /elsewhere\n' ;;
    *) [ -z "${BUILD_FAILS:-}" ] || { echo "Demo.swift:1: error: it broke"; exit 65; }; echo "** BUILD SUCCEEDED **" ;;
esac
STUB
printf '#!/bin/sh\necho "open $*" >> "$CALLS"\n' > "$DIR/bin/open"
chmod +x "$DIR/bin/"*
cat > "$DIR/simulators.json" <<'JSON'
{"devices": {
  "com.apple.CoreSimulator.SimRuntime.iOS-26-2": [{"name": "iPad Air 11-inch (M3)", "udid": "IPAD-26"},
    {"name": "iPhone 17", "udid": "IPHONE-26"}],
  "com.apple.CoreSimulator.SimRuntime.iOS-27-2": [{"name": "iPad (A16)", "udid": "IPAD-27"},
    {"name": "iPad mini (A17 Pro)", "udid": "MINI-27"}]
}}
JSON
# A new simulator is named after its device type; the last two were renamed.
cat > "$DIR/own-names.json" <<'JSON'
{"devices": {
  "com.apple.CoreSimulator.SimRuntime.iOS-26-2": [
    {"name": "iPad mini (A17 Pro)", "udid": "MINI-26", "deviceTypeIdentifier": "TYPE.iPad-mini-A17-Pro"},
    {"name": "iPhone 17", "udid": "IPHONE-26", "deviceTypeIdentifier": "TYPE.iPhone-17"}],
  "com.apple.CoreSimulator.SimRuntime.iOS-27-2": [
    {"name": "iPad Pro 13-inch (M5)", "udid": "PRO-27", "deviceTypeIdentifier": "TYPE.iPad-Pro-13-inch-M5-12GB"},
    {"name": "iPad (Mine)", "udid": "OWN-IPAD", "deviceTypeIdentifier": "TYPE.iPad-Pro-13-inch-M5-12GB"},
    {"name": "iPhone (Mine)", "udid": "OWN-IPHONE", "deviceTypeIdentifier": "TYPE.iPhone-18-Pro"}]
}}
JSON
sed -i.bak 's/TYPE\./com.apple.CoreSimulator.SimDeviceType./' "$DIR/own-names.json"
grep -v '"PRO-27"' "$DIR/own-names.json" > "$DIR/own-or-mini.json"
sed 's/"name": "iPhone 17"/"name": "iPhone (Old)"/' "$DIR/own-names.json" > "$DIR/only-own-iphones.json"
cat > "$DIR/phones.json" <<'JSON'
{"result": {"devices": [
  {"deviceProperties": {"name": "Away iPad"}, "hardwareProperties": {"deviceType": "iPad"},
   "connectionProperties": {"tunnelState": "unavailable"}},
  {"deviceProperties": {"name": "Desk iPad"}, "hardwareProperties": {"deviceType": "iPad"},
   "connectionProperties": {"tunnelState": "connected"}},
  {"deviceProperties": {"name": "Pocket iPhone"}, "hardwareProperties": {"deviceType": "iPhone"},
   "connectionProperties": {"tunnelState": "connected"}}
]}}
JSON
export PATH="$DIR/bin:$PATH" CALLS SIMULATORS="$DIR/simulators.json" PHONES="$DIR/phones.json" \
    PRODUCTS="$DIR/products"
unset IPAD_SIMULATOR SIMULATOR_FAMILY DEVICE_KIND DERIVED_DATA IPAD IPAD_LAUNCH UNTRUSTED BUILD_FAILS
# Usage: run <script> [args...]; runs it in the stand-in app folder, keeping its output and status.
run() {
    local script="$1"; shift
    : > "$CALLS"
    [ "$#" -gt 0 ] || set -- ios/Demo.xcodeproj Demo-iPad CODE_SIGNING_ALLOWED=NO
    STATUS=0
    OUTPUT="$(cd "$DIR/app" && "$script" "$@" 2>&1)" || STATUS=$?
}

run "$SIMULATOR"
check "the simulator script starts the app on the iPad it chooses, as the UI tests do" \
    '[[ $STATUS == 0 && "$OUTPUT" == *"iPad (A16) on iOS 27.2"* ]] && called "simctl launch IPAD-27 com.example.Demo"'
check "it builds in the app folder it was run from, not the kit's" \
    "called \"-derivedDataPath ios/build CODE_SIGNING_ALLOWED=NO build (in $DIR/app)\""
check "it installs the app the build settings name" "called \"simctl install IPAD-27 $DIR/products/Demo.app\""
SIMULATOR_FAMILY=iPhone run "$SIMULATOR"
check "SIMULATOR_FAMILY=iPhone starts it on an iPhone" 'called "simctl launch IPHONE-26 "'
DEVICE_KIND=iPhone run "$SIMULATOR"
check "DEVICE_KIND, Turnkeeper's name, works too" 'called "simctl launch IPHONE-26 "'
IPAD_SIMULATOR="iPad mini (A17 Pro)" run "$SIMULATOR"
check "IPAD_SIMULATOR picks the simulator" 'called "simctl launch MINI-27 "'
IPAD_SIMULATOR="iPad 1" run "$SIMULATOR"
check "a simulator that isn't installed stops it" \
    '[[ $STATUS == 1 && "$OUTPUT" == *"no iPad 1 simulator is installed."* ]] && ! called xcodebuild'
SIMULATORS="$DIR/own-names.json" run "$SIMULATOR"
check "a simulator with a name of its own is left alone, though it is listed last" 'called "simctl launch PRO-27 "'
SIMULATORS="$DIR/own-or-mini.json" run "$SIMULATOR"
check "even an iPad mini on an older iOS is taken before it" 'called "simctl launch MINI-26 "'
SIMULATORS="$DIR/own-names.json" SIMULATOR_FAMILY=iPhone run "$SIMULATOR"
check "an iPhone with a name of its own is left alone too" 'called "simctl launch IPHONE-26 "'
check "and nothing is said about it" '[[ "$OUTPUT" != *"name of its own"* ]]'
SIMULATORS="$DIR/only-own-iphones.json" SIMULATOR_FAMILY=iPhone run "$SIMULATOR"
check "where there is no other, it is taken, with a warning" \
    'called "simctl launch OWN-IPHONE " && [[ "$OUTPUT" == *"name of its own is installed. It may be signed in"* ]]'
SIMULATORS="$DIR/own-names.json" IPAD_SIMULATOR="iPad (Mine)" run "$SIMULATOR"
check "IPAD_SIMULATOR can still name it, without a warning" \
    'called "simctl launch OWN-IPAD " && [[ "$OUTPUT" != *"name of its own"* ]]'
BUILD_FAILS=1 run "$SIMULATOR"
check "a failed build stops before installing the app an earlier build left, and says why" \
    '[[ $STATUS == 1 && "$OUTPUT" == *"error: it broke"* && "$OUTPUT" == *"the build failed."* ]] && ! called "simctl install"'
run "$SIMULATOR" ios/Demo.xcodeproj
check "it needs a project and a scheme" '[[ $STATUS == 2 && "$OUTPUT" == *"Usage:"* ]]'

run "$INSTALL"
check "the install script installs on the first connected iPad and starts the app" \
    "[[ \$STATUS == 0 ]] && called \"device install app --device Desk iPad $DIR/products/Demo.app\" \
     && called \"process launch --device Desk iPad com.example.Demo\""
check "it builds for a device, in the app folder" \
    "called \"-destination generic/platform=iOS -derivedDataPath ios/build CODE_SIGNING_ALLOWED=NO \
-allowProvisioningUpdates build (in $DIR/app)\""
DEVICE_KIND=iPhone run "$INSTALL"
check "DEVICE_KIND=iPhone installs on the iPhone" 'called "install app --device Pocket iPhone "'
IPAD_LAUNCH=no run "$INSTALL"
check "IPAD_LAUNCH=no leaves the app closed" 'called "install app" && ! called "process launch"'
BUILD_FAILS=1 run "$INSTALL"
check "a failed build stops before installing, and says why" \
    '[[ $STATUS == 1 && "$OUTPUT" == *"error: it broke"* && "$OUTPUT" == *"the build failed."* ]] && ! called "install app"'
UNTRUSTED=1 run "$INSTALL"
check "an untrusted developer profile says where to trust it" \
    '[[ $STATUS == 1 && "$OUTPUT" == *"VPN & Device Management"* ]]'
PHONES="$DIR/simulators.json" run "$INSTALL"
check "no connected device stops it" '[[ $STATUS != 0 ]] && ! called "install app"'
echo "device scripts: all checks passed"
