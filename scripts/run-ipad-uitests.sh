#!/bin/sh
# Runs an app's UI tests in an iPad simulator, or with SIMULATOR_FAMILY=iPhone in an iPhone one (docs/specs/ui-tests).
# Run it from the app's root folder; paths are taken from there:
#
#   .build/checkouts/tabletop-kit/scripts/run-ipad-uitests.sh <project> <scheme> <ui-test target> [xcodebuild args...]
#
# for example `… ios/Mapsmith.xcodeproj Mapsmith-iPad MapsmithUITests CODE_SIGNING_ALLOWED=NO`. What follows the
# target goes to `xcodebuild test` as is: build settings (CODE_SIGNING_ALLOWED=NO, TABLESIDE_SYNC_CONTAINER=) or
# options (-skipPackageUpdates).
#
# Each run drives a simulator of its own: a copy of the one chosen, erased first and deleted afterward. A simulator
# that is used again keeps what earlier runs saved, and the CI Macs run several jobs at once, which would otherwise
# share one simulator. On the CI Macs (toolkit-ci-runner's simulator.sh installed), a run instead borrows its CI
# slot's simulator, which stays booted between jobs and is reset rather than erased: booting one costs minutes of CPU.
#
# The run's result bundle keeps each test's screen recording and screenshots. When the run fails, xcodebuild's own
# reasons are printed: a test that never reports, because the app or the runner died, is named only there.
#
# IPAD_SIMULATOR    name of the simulator to copy, of either family (default: a SIMULATOR_FAMILY device on the newest
#                   iOS installed)
# SIMULATOR_FAMILY  iPad (the default) or iPhone; DEVICE_KIND, Turnkeeper's older name for it, is read too
# ONLY              tests to run, space-separated, such as "LayoutUITests/testEmptyWindowInPortrait" (default: all)
# CI_SIMULATOR      the CI slot hook (default: toolkit-ci-runner's); set it to /nonexistent on a CI Mac to run on a
#                   copy of your own, as on any other Mac
# DERIVED_DATA      xcodebuild's derived data folder (default: ios/build)
# RESULT_BUNDLE     where the result bundle is kept (default: $DERIVED_DATA/UITests.xcresult)
set -eu

usage() {
    echo "Usage: run-ipad-uitests.sh <project> <scheme> <ui-test target> [xcodebuild args...]" >&2
    exit 2
}

main() {
    [ "$#" -ge 3 ] || usage
    PROJECT="$1" SCHEME="$2" TEST_TARGET="$3"
    shift 3
    FAMILY="${SIMULATOR_FAMILY:-${DEVICE_KIND:-iPad}}"
    case "$FAMILY" in iPad | iPhone) ;; *) fail "SIMULATOR_FAMILY must be iPad or iPhone, not \"$FAMILY\"." ;; esac
    CI_SIMULATOR="${CI_SIMULATOR:-/usr/local/libexec/ci-slots/simulator.sh}"
    DERIVED_DATA="${DERIVED_DATA:-ios/build}"
    RESULT="${RESULT_BUNDLE:-$DERIVED_DATA/UITests.xcresult}"

    SOURCE="$(simulator_id)"
    [ -n "$SOURCE" ] || fail "$(missing_simulator)"
    LOG="$(mktemp)"
    take_simulator
    trap 'exit 1' INT TERM
    run_tests "$@"
}

fail() {
    echo "Running the UI tests failed: $1" >&2
    exit 1
}

missing_simulator() {
    if [ -n "${IPAD_SIMULATOR:-}" ]; then
        echo "no simulator named \"$IPAD_SIMULATOR\" is installed."
    else
        echo "no $FAMILY simulator is installed."
    fi
}

# Prints the identifier of the simulator named by IPAD_SIMULATOR, or otherwise of a FAMILY device on the newest
# installed iOS version; nothing when there is none.
simulator_id() {
    xcrun simctl list devices available --json | WANTED="${IPAD_SIMULATOR:-}" FAMILY="$FAMILY" /usr/bin/python3 -c '
import json
import os
import sys

wanted = os.environ["WANTED"]
family = os.environ["FAMILY"]
runtimes = json.load(sys.stdin)["devices"]


def version(runtime):
    digits = runtime.rsplit("iOS-", 1)[-1].split("-")
    return [int(part) for part in digits if part.isdigit()]


candidates = [
    (version(runtime), device)
    for runtime, devices in runtimes.items() if "iOS" in runtime
    for device in devices
    if (device["name"] == wanted if wanted else device["name"].startswith(family))
]
candidates.sort(key=lambda pair: pair[0])
print(candidates[-1][1]["udid"] if candidates else "")
'
}

# Sets DEVICE: the CI slot's simulator where the hook is installed and lends one, otherwise a fresh copy of SOURCE.
take_simulator() {
    DEVICE=""
    if [ -x "$CI_SIMULATOR" ]; then
        DEVICE="$("$CI_SIMULATOR" checkout "$SOURCE")" || fail "the CI slot hook $CI_SIMULATOR lent no simulator."
    fi
    if [ -n "$DEVICE" ]; then
        trap give_back EXIT
        echo "Running the UI tests on simulator $DEVICE, this CI slot's (kept booted, reset)..."
    else
        DEVICE="$(xcrun simctl clone "$SOURCE" "UI tests $$")" \
            || fail "simulator $SOURCE couldn't be copied (is it booted?)."
        trap remove_copy EXIT
        xcrun simctl erase "$DEVICE"
        echo "Running the UI tests on simulator $DEVICE, a fresh copy of $SOURCE..."
    fi
}

# Called from the EXIT trap that take_simulator sets.
# shellcheck disable=SC2329
give_back() {
    "$CI_SIMULATOR" checkin "$DEVICE" >/dev/null 2>&1 || true
    rm -f "$LOG"
}

# Called from the EXIT trap that take_simulator sets.
# shellcheck disable=SC2329
remove_copy() {
    xcrun simctl shutdown "$DEVICE" >/dev/null 2>&1 || true
    xcrun simctl delete "$DEVICE" >/dev/null 2>&1 || true
    rm -f "$LOG"
}

run_tests() {
    set -- -project "$PROJECT" -scheme "$SCHEME" -destination "platform=iOS Simulator,id=$DEVICE" \
        -derivedDataPath "$DERIVED_DATA" -resultBundlePath "$RESULT" "$@"
    set -f # ONLY's names are not file patterns.
    for test in ${ONLY:-}; do set -- "$@" -only-testing:"$TEST_TARGET/$test"; done
    set +f
    rm -rf "$RESULT"

    STATUS=0
    xcodebuild test "$@" > "$LOG" 2>&1 || STATUS=$?
    print_summary
    if [ "$STATUS" -ne 0 ]; then
        echo "Why the run failed, as xcodebuild tells it:"
        sed -n '/^Failing tests:/,/^\*\* TEST/p; /^Testing failed:/,/^\*\* TEST/p' "$LOG" | head -n 60
    fi
    echo "The result bundle is $RESULT."
    exit "$STATUS"
}

# Each test's result, and each failure's whole message: an assertion's message can run over many lines, such as an
# element tree, which a line-by-line filter would cut after the first. Without any, the log's last lines.
print_summary() {
    SUMMARY="$(awk '/Test Case / { inError = 0; if (/(passed|failed)/) print; next }
                    /\*\* TEST/ { inError = 0; print; next }
                    / error: / { inError = 1 }
                    inError { print }' "$LOG" | head -n 3000)"
    if [ -n "$SUMMARY" ]; then echo "$SUMMARY"; else tail -n 20 "$LOG"; fi
}

main "$@"
