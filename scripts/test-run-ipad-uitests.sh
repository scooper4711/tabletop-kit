#!/usr/bin/env bash
# check() evals its quoted expression, so the variables in it are used, and expand, there.
# shellcheck disable=SC2016,SC2034
# Checks run-ipad-uitests.sh against stand-ins for xcrun, xcodebuild and the CI slot hook, so no simulator is ever
# created or booted (docs/specs/ui-tests).
set -euo pipefail
cd "$(dirname "$0")/.."
SCRIPT="$PWD/scripts/run-ipad-uitests.sh"
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
CALLS="$DIR/calls"
check() { if ! eval "$2"; then echo "FAIL: $1" >&2; cat "$CALLS" >&2 2>/dev/null || true; exit 1; fi; }

mkdir -p "$DIR/bin" "$DIR/app"
cat > "$DIR/bin/xcrun" <<'EOF'
#!/bin/sh
echo "xcrun $*" >> "$CALLS"
case "$2" in
    list) cat "$DEVICES" ;;
    clone) [ -z "${CLONE_FAILS:-}" ] || exit 1; echo COPY-1 ;;
    get) if [ "$4" = tests ]; then cat "$TESTS"; else cat "$ACTIVITIES"; fi ;;
esac
EOF
cat > "$DIR/bin/xcodebuild" <<'EOF'
#!/bin/sh
echo "xcodebuild $*" >> "$CALLS"
cat "$XCODEBUILD_OUTPUT"
[ -z "${MAKES_BUNDLE:-}" ] || mkdir -p ios/build/UITests.xcresult
exit "${XCODEBUILD_STATUS:-0}"
EOF
cat > "$DIR/ci-hook" <<'EOF'
#!/bin/sh
echo "hook $*" >> "$CALLS"
[ -z "${HOOK_FAILS:-}" ] || exit 1
[ "$1" = checkout ] && echo "${SLOT_DEVICE-SLOT-1}"
exit 0
EOF
chmod +x "$DIR/bin/xcrun" "$DIR/bin/xcodebuild" "$DIR/ci-hook"
cat > "$DIR/devices.json" <<'EOF'
{"devices": {
  "com.apple.CoreSimulator.SimRuntime.iOS-18-5": [
    {"name": "iPad Air 11-inch (M3)", "udid": "IPAD-18"},
    {"name": "iPhone 16e", "udid": "IPHONE-18"}],
  "com.apple.CoreSimulator.SimRuntime.iOS-26-2": [
    {"name": "iPad Pro 13-inch (M4)", "udid": "IPAD-26"},
    {"name": "iPhone 17", "udid": "IPHONE-26"}],
  "com.apple.CoreSimulator.SimRuntime.watchOS-11-0": [{"name": "iPad Watch", "udid": "WATCH"}]
}}
EOF
printf '%s\n' "Test Case '-[A testOne]' started." "Test Case '-[A testOne]' passed (1.0 seconds)." \
    "** TEST SUCCEEDED **" > "$DIR/passed.log"
export PATH="$DIR/bin:$PATH" CALLS DEVICES="$DIR/devices.json" XCODEBUILD_OUTPUT="$DIR/passed.log"
export CI_SIMULATOR=/nonexistent
unset IPAD_SIMULATOR SIMULATOR_FAMILY DEVICE_KIND ONLY DERIVED_DATA RESULT_BUNDLE SLOT_DEVICE CLONE_FAILS \
    HOOK_FAILS XCODEBUILD_STATUS

# Usage: run [args...]; runs the script in the stand-in app folder with the app's usual arguments, or the ones given,
# keeping its output in OUTPUT and its status in STATUS.
run() {
    : > "$CALLS"
    [ "$#" -gt 0 ] || set -- ios/App.xcodeproj App-iPad AppUITests CODE_SIGNING_ALLOWED=NO
    STATUS=0
    OUTPUT="$(cd "$DIR/app" && "$SCRIPT" "$@" 2>&1)" || STATUS=$?
}
called() { grep -qF -- "$1" "$CALLS"; }
xcodebuild_call() { grep '^xcodebuild ' "$CALLS"; }

run ios/App.xcodeproj App-iPad
check "fewer than three arguments are refused" '[[ $STATUS -eq 2 && "$OUTPUT" == Usage:* ]]'
check "and nothing runs" '[[ ! -s "$CALLS" ]]'

mkdir -p "$DIR/app/ios/build/UITests.xcresult"
run
check "a run passes" '[[ $STATUS -eq 0 && "$OUTPUT" == *"testOne]'"'"' passed"* ]]'
check "a test's start isn't printed" '[[ "$OUTPUT" != *started* ]]'
check "the newest iOS's iPad is copied" 'called "xcrun simctl clone IPAD-26 UI tests"'
check "its name and iOS version are printed" \
    '[[ "$OUTPUT" == *"The simulator chosen is iPad Pro 13-inch (M4) on iOS 26.2."* ]]'
check "the copy is erased first" 'called "xcrun simctl erase COPY-1"'
check "and shut down and deleted afterward" \
    'called "xcrun simctl shutdown COPY-1" && called "xcrun simctl delete COPY-1"'
check "xcodebuild gets the project, scheme, simulator, folders and the app's own arguments" \
    '[[ "$(xcodebuild_call)" == "xcodebuild test -project ios/App.xcodeproj -scheme App-iPad -destination platform=iOS Simulator,id=COPY-1 -derivedDataPath ios/build -resultBundlePath ios/build/UITests.xcresult CODE_SIGNING_ALLOWED=NO" ]]'
check "the old result bundle is removed" '[[ ! -e "$DIR/app/ios/build/UITests.xcresult" ]]'
check "the result bundle is named" '[[ "$OUTPUT" == *"The result bundle is ios/build/UITests.xcresult."* ]]'

SIMULATOR_FAMILY=iPhone run
check "SIMULATOR_FAMILY=iPhone copies the newest iPhone" 'called "xcrun simctl clone IPHONE-26 "'
DEVICE_KIND=iPhone run
check "Turnkeeper's DEVICE_KIND is read too" 'called "xcrun simctl clone IPHONE-26 "'
SIMULATOR_FAMILY=Watch run
check "another family is refused" '[[ $STATUS -eq 1 && "$OUTPUT" == *"must be iPad or iPhone"* ]]'
IPAD_SIMULATOR="iPad Air 11-inch (M3)" run
check "IPAD_SIMULATOR names the simulator to copy" 'called "xcrun simctl clone IPAD-18 "'
IPAD_SIMULATOR="iPhone 16e" run
check "even an iPhone" 'called "xcrun simctl clone IPHONE-18 "'
IPAD_SIMULATOR="iPad Mini" run
check "a simulator that isn't installed is refused by name" \
    '[[ $STATUS -eq 1 && "$OUTPUT" == *"no simulator named \"iPad Mini\""* ]] && ! called xcodebuild'

cat > "$DIR/minis.json" <<'EOF'
{"devices": {
  "com.apple.CoreSimulator.SimRuntime.iOS-18-5": [{"name": "iPad (A16)", "udid": "A16-18"}],
  "com.apple.CoreSimulator.SimRuntime.iOS-27-2": [
    {"name": "iPad (A16)", "udid": "A16-27"},
    {"name": "iPad Pro 13-inch (M5)", "udid": "PRO-27"},
    {"name": "iPad mini (A20 Pro)", "udid": "MINI-27"}]
}}
EOF
DEVICES="$DIR/minis.json" run
check "the iPad (A16) is taken before a Pro, and before a mini listed last" 'called "xcrun simctl clone A16-27 "'
IPAD_SIMULATOR="iPad mini (A20 Pro)" DEVICES="$DIR/minis.json" run
check "IPAD_SIMULATOR can still name the mini" 'called "xcrun simctl clone MINI-27 "'
grep -v '"A16-27"' "$DIR/minis.json" > "$DIR/no-new-a16.json"
DEVICES="$DIR/no-new-a16.json" run
check "another iPad on the newest iOS is taken before an iPad (A16) on an older one" \
    'called "xcrun simctl clone PRO-27 "'
grep -v -e '"A16-27"' -e '"PRO-27"' "$DIR/minis.json" > "$DIR/new-mini.json"
DEVICES="$DIR/new-mini.json" run
check "a mini comes last, even on a newer iOS" 'called "xcrun simctl clone A16-18 "'
grep -v -e '"A16-' -e '"PRO-27"' "$DIR/minis.json" > "$DIR/only-mini.json"
DEVICES="$DIR/only-mini.json" run
check "a mini is taken where it is the only iPad" 'called "xcrun simctl clone MINI-27 "'

cat > "$DIR/duo.json" <<'EOF'
{"devices": {
  "com.apple.CoreSimulator.SimRuntime.iOS-27-2": [{"name": "iPhone 17", "udid": "PHONE-27"}],
  "com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4": [{"name": "iPhone Duo", "udid": "DUO-27"}]
}}
EOF
SIMULATOR_FAMILY=iPhone DEVICES="$DIR/duo.json" run
check "a device's own runtime isn't read as a newer iOS (#215)" 'called "xcrun simctl clone PHONE-27 "'
check "and the version printed is the iOS one" '[[ "$OUTPUT" == *"iPhone 17 on iOS 27.2"* ]]'
IPAD_SIMULATOR="iPhone Duo" DEVICES="$DIR/duo.json" run
check "IPAD_SIMULATOR can still name the device on its own runtime" 'called "xcrun simctl clone DUO-27 "'

cat > "$DIR/iphones.json" <<'EOF'
{"devices": {
  "com.apple.CoreSimulator.SimRuntime.iOS-18-5": [{"name": "iPhone 18 Pro", "udid": "PRO-18"}],
  "com.apple.CoreSimulator.SimRuntime.iOS-27-2": [
    {"name": "iPhone 18 Pro", "udid": "PRO-27"},
    {"name": "iPhone SE (3rd generation)", "udid": "SE-27"}]
}}
EOF
SIMULATOR_FAMILY=iPhone DEVICES="$DIR/iphones.json" run
check "the iPhone 18 Pro is taken before an iPhone SE listed last" 'called "xcrun simctl clone PRO-27 "'
SIMULATOR_FAMILY=iPhone IPAD_SIMULATOR="iPhone SE (3rd generation)" DEVICES="$DIR/iphones.json" run
check "IPAD_SIMULATOR can still name the iPhone SE" 'called "xcrun simctl clone SE-27 "'
grep -v '"PRO-27"' "$DIR/iphones.json" > "$DIR/no-new-pro.json"
SIMULATOR_FAMILY=iPhone DEVICES="$DIR/no-new-pro.json" run
check "another iPhone on the newest iOS is taken before an iPhone 18 Pro on an older one" \
    'called "xcrun simctl clone SE-27 "'

echo '{"devices": {}}' > "$DIR/none.json"
DEVICES="$DIR/none.json" run
check "no simulator of the family is refused" '[[ $STATUS -eq 1 && "$OUTPUT" == *"no iPad simulator is installed."* ]]'
CLONE_FAILS=1 run
check "a copy that fails is refused" '[[ $STATUS -eq 1 && "$OUTPUT" == *"couldn'"'"'t be copied"* ]] && ! called xcodebuild'

ONLY="LayoutUITests/testOne SearchUITests" run
check "ONLY runs the tests named, in the UI-test target" \
    '[[ "$(xcodebuild_call)" == *" -only-testing:AppUITests/LayoutUITests/testOne -only-testing:AppUITests/SearchUITests" ]]'
touch "$DIR/app/Layout1"
ONLY="Layout*" run
check "ONLY's names are not file patterns" '[[ "$(xcodebuild_call)" == *" -only-testing:AppUITests/Layout*" ]]'
DERIVED_DATA=build/ui RESULT_BUNDLE=tmp/ui.xcresult run
check "DERIVED_DATA and RESULT_BUNDLE move the folders" \
    '[[ "$(xcodebuild_call)" == *"-derivedDataPath build/ui -resultBundlePath tmp/ui.xcresult"* ]]'

CI_SIMULATOR="$DIR/ci-hook" run
check "the CI slot hook lends its simulator" 'called "hook checkout IPAD-26" && [[ "$OUTPUT" == *"SLOT-1, this CI slot"* ]]'
check "it runs on it, uncopied" 'called "id=SLOT-1 " && ! called "simctl clone" && ! called "simctl erase"'
check "and gives it back" 'called "hook checkin SLOT-1"'
CI_SIMULATOR="$DIR/ci-hook" SIMULATOR_COPY=1 run
check "SIMULATOR_COPY=1 runs on a copy of its own, even where the CI slot hook is installed" \
    '! called "hook checkout" && called "xcrun simctl clone IPAD-26 " && [[ "$OUTPUT" == *"a fresh copy of"* ]]'
CI_SIMULATOR="$DIR/ci-hook" SLOT_DEVICE="" run
check "a hook that lends none leaves a copy of one's own" 'called "hook checkout" && called "xcrun simctl clone IPAD-26 "'
CI_SIMULATOR="$DIR/ci-hook" HOOK_FAILS=1 run
check "a hook that fails stops the run" \
    '[[ $STATUS -eq 1 && "$OUTPUT" == *"ci-hook failed."* ]] && ! called xcodebuild && ! called "simctl clone"'
# Not run without CI_SIMULATOR: on a CI Mac that would borrow a real simulator.
check "CI_SIMULATOR defaults to toolkit-ci-runner's hook, and a caller's value overrides it" \
    'grep -qF "CI_SIMULATOR:-/usr/local/libexec/ci-slots/simulator.sh" "$SCRIPT"'

printf '%s\n' "Test Case '-[A testTwo]' started." "/x/A.swift:9: error: -[A testTwo] : Not found." \
    "  Element tree:" "    Button" "Test Case '-[A testTwo]' failed (2.0 seconds)." "Failing tests:" \
    "	A.testTwo()" "** TEST FAILED **" > "$DIR/failed.log"
XCODEBUILD_OUTPUT="$DIR/failed.log" XCODEBUILD_STATUS=65 run
check "a failed run fails with xcodebuild's status" '[[ $STATUS -eq 65 ]]'
check "an error's whole message is printed" '[[ "$OUTPUT" == *"error: -[A testTwo]"*"Element tree:"*"    Button"* ]]'
check "and xcodebuild's reasons" '[[ "$OUTPUT" == *"Why the run failed"*"Failing tests:"*"A.testTwo()"* ]]'
check "the copy is removed after a failure too" 'called "xcrun simctl delete COPY-1"'
check "and the counts" '[[ "$OUTPUT" == *"UI tests: 0 passed, 0 skipped, 1 failed."* ]]'

# As XCTest logs them: the reason on the line before, over several lines or not given at all.
printf '%s\n' "Test Case '-[A testOne]' started." "Test Case '-[A testOne]' passed (1.0 seconds)." \
    "Test Case '-[A testLore]' started." "/x/A.swift:4: -[A testLore] : Test skipped - No lore: add a book." \
    "More about it." "Test Case '-[A testLore]' skipped (0.1 seconds)." \
    "Test Case '-[A testBare]' started." "/x/A.swift:6: -[A testBare] : Test skipped" \
    "Test Case '-[A testBare]' skipped (0.2 seconds)." "** TEST SUCCEEDED **" > "$DIR/skipped.log"
XCODEBUILD_OUTPUT="$DIR/skipped.log" run
check "a skipped test doesn't fail the run" '[[ $STATUS -eq 0 ]]'
check "it is printed on one line, with its reason" \
    'grep -qxF "Test Case '"'-[A testLore]'"' skipped (0.1 seconds). No lore: add a book." <<< "$OUTPUT"'
check "or without one, when the test gives none" \
    'grep -qxF "Test Case '"'-[A testBare]'"' skipped (0.2 seconds)." <<< "$OUTPUT"'
check "and the run counts all three results on one line" \
    'grep -qxF "UI tests: 1 passed, 2 skipped, 0 failed." <<< "$OUTPUT"'
echo "Ending the build early." > "$DIR/other.log"
XCODEBUILD_OUTPUT="$DIR/other.log" XCODEBUILD_STATUS=1 run
check "without test results the log's end is printed" '[[ $STATUS -eq 1 && "$OUTPUT" == *"Ending the build early."* ]]'
# A build that fails ends with only "** TEST INTERRUPTED **", which neither "Failing tests:" nor "Testing failed:"
# introduces (#221, Pluck's first nightly run).
printf '%s\n' "PhaseScriptExecution Stamp\\ version" "cd /x" "fatal: No names found, cannot describe anything." \
    "Command PhaseScriptExecution failed with a nonzero exit code" "** TEST INTERRUPTED **" > "$DIR/build.log"
XCODEBUILD_OUTPUT="$DIR/build.log" XCODEBUILD_STATUS=75 run
check "a failed build says why: the failed command, with the lines before it" \
    '[[ $STATUS -eq 75 && "$OUTPUT" == *"Why the run failed"*"fatal: No names found"*"PhaseScriptExecution failed"* ]]'
printf '%s\n' "Resolve packages" "Testing cancelled because the build failed." "** TEST INTERRUPTED **" \
    > "$DIR/cancelled.log"
XCODEBUILD_OUTPUT="$DIR/cancelled.log" XCODEBUILD_STATUS=75 run
check "a cancelled run says why" '[[ "$OUTPUT" == *"Why the run failed"*"Testing cancelled because the build failed."* ]]'
printf '%s\n' "Step one." "Step two, the last." "** TEST INTERRUPTED **" > "$DIR/unknown.log"
XCODEBUILD_OUTPUT="$DIR/unknown.log" XCODEBUILD_STATUS=75 run
check "with no reason it knows, it prints the log's end under the heading" \
    '[[ "$OUTPUT" == *"Why the run failed"*"Step two, the last."* ]]'
QUOTED='    print("a\nb\c", foo)'
{ echo "/x/A.swift:3:5: error: cannot find 'foo' in scope"; printf '%s\n' "$QUOTED"; seq 40
  echo "** TEST INTERRUPTED **"; } > "$DIR/compile.log"
XCODEBUILD_OUTPUT="$DIR/compile.log" XCODEBUILD_STATUS=65 run
check "a compile error out of the log end's reach is found after the heading" \
    '[[ "$OUTPUT" == *"Why the run failed"*"cannot find '"'"'foo'"'"' in scope"* ]]'
check "a quoted source line keeps its backslashes, and what follows them" \
    '[[ "${OUTPUT#*Why the run failed}" == *"$QUOTED"* && "$OUTPUT" == *"The result bundle is"* ]]'

# The slow steps (R7). What they are is checked in test-slow-steps.rb.
echo '{"testNodes": [{"nodeType": "Test Case", "nodeIdentifier": "A/testOne()", "durationInSeconds": 61}]}' \
    > "$DIR/tests.json"
echo '{"testRuns": [{"activities": [{"activityType": "internal", "startTime": 1, "title": "Tap"}]}]}' \
    > "$DIR/activities.json"
export TESTS="$DIR/tests.json" ACTIVITIES="$DIR/activities.json"
run
check "without a result bundle, no slow steps are looked for" '! called xcresulttool && [[ "$OUTPUT" != *"slow step"* ]]'
export MAKES_BUNDLE=1
run
check "a passed run lists its slow steps" \
    '[[ $STATUS -eq 0 && "$OUTPUT" == *"Steps that took 20 s or longer:"*"61 s  A/testOne(): Tap"* ]]'
XCODEBUILD_OUTPUT="$DIR/failed.log" XCODEBUILD_STATUS=65 run
check "a failed run does too, and keeps its status" '[[ $STATUS -eq 65 && "$OUTPUT" == *"61 s  A/testOne(): Tap"* ]]'
SLOW_STEP_SECONDS=62 run
check "SLOW_STEP_SECONDS says what is slow" '[[ "$OUTPUT" == *"No step of a UI test took 62 s or longer."* ]]'
echo "not JSON" > "$DIR/tests.json"
run
check "a bundle that can't be read is one line, and the run still passes" \
    '[[ $STATUS -eq 0 && "$OUTPUT" == *"The slow steps couldn'"'"'t be read"* ]]'
XCODEBUILD_OUTPUT="$DIR/failed.log" XCODEBUILD_STATUS=65 run
check "or still fails with its own status" '[[ $STATUS -eq 65 && "$OUTPUT" == *"The result bundle is"* ]]'
printf '#!/bin/sh\nexit 3\n' > "$DIR/bin/ruby"; chmod +x "$DIR/bin/ruby"
run
check "nor does a Ruby that fails change the status" \
    '[[ $STATUS -eq 0 && "$OUTPUT" == *"The slow steps couldn'"'"'t be read."* ]]'
echo "run-ipad-uitests: all checks passed"
