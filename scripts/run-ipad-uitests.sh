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
#                   iOS installed: the iPad (A16) if there is one, and an iPad mini only where there is no other iPad)
# SIMULATOR_FAMILY  iPad (the default) or iPhone; DEVICE_KIND, Turnkeeper's older name for it, is read too
# ONLY              tests to run, space-separated, such as "LayoutUITests/testEmptyWindowInPortrait" (default: all)
# SIMULATOR_COPY    1 runs on a copy of your own, as on any other Mac, even where the CI slot hook is installed: for a
#                   run outside the CI slots, such as a nightly job
# CI_SIMULATOR      the CI slot hook (default: toolkit-ci-runner's)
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

    CHOSEN="$(chosen_simulator)"
    [ -n "$CHOSEN" ] || fail "$(missing_simulator)"
    SOURCE="${CHOSEN%% *}"
    echo "The simulator chosen is ${CHOSEN#* }."
    DEVICE="" IS_BORROWED=""
    LOG="$(mktemp)"
    trap clean_up EXIT
    trap 'exit 1' INT TERM
    take_simulator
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

# Prints the identifier, name and iOS version of the simulator named by IPAD_SIMULATOR, or otherwise of a FAMILY
# device on the newest installed iOS; nothing when there is none. An iPad mini is so narrow that an app may lay itself
# out differently, so it comes last, even behind an older iOS.
chosen_simulator() {
    xcrun simctl list devices available --json | WANTED="${IPAD_SIMULATOR:-}" FAMILY="$FAMILY" /usr/bin/python3 -c '
import json
import os
import sys

wanted = os.environ["WANTED"]
family = os.environ["FAMILY"]
runtimes = json.load(sys.stdin)["devices"]


# A runtime is iOS-27-2, or one made for a device, such as iOS-27-2-iPhone19-4: its version stops at the first part
# that is not a number (#215).
def version(runtime):
    installed = []
    for part in runtime.rsplit("iOS-", 1)[-1].split("-"):
        if not part.isdigit():
            break
        installed.append(int(part))
    return installed


def is_plain(runtime):
    return all(part.isdigit() for part in runtime.rsplit("iOS-", 1)[-1].split("-"))


# Among equal versions, the plain runtime comes before one made for a device.
def rank(candidate):
    installed, plain, device = candidate
    if family != "iPad":
        return (installed, plain)
    return ("mini" not in device["name"], installed, plain, device["name"] == "iPad (A16)")


candidates = [
    (version(runtime), is_plain(runtime), device)
    for runtime, devices in runtimes.items() if "iOS" in runtime
    for device in devices
    if (device["name"] == wanted if wanted else device["name"].startswith(family))
]
candidates.sort(key=rank)
if candidates:
    installed, _, device = candidates[-1]
    print(device["udid"], device["name"], "on iOS", ".".join(map(str, installed)))
'
}

# Sets DEVICE: the CI slot's simulator where the hook is installed and lends one, otherwise a fresh copy of SOURCE.
take_simulator() {
    if [ "${SIMULATOR_COPY:-}" != 1 ] && [ -x "$CI_SIMULATOR" ]; then
        IS_BORROWED=yes
        DEVICE="$("$CI_SIMULATOR" checkout "$SOURCE")" || fail "the CI slot hook $CI_SIMULATOR failed."
    fi
    if [ -n "$DEVICE" ]; then
        echo "Running the UI tests on simulator $DEVICE, this CI slot's (kept booted, reset)..."
    else
        IS_BORROWED=""
        DEVICE="$(xcrun simctl clone "$SOURCE" "UI tests $$")" \
            || fail "simulator $SOURCE couldn't be copied (is it booted?)."
        xcrun simctl erase "$DEVICE"
        echo "Running the UI tests on simulator $DEVICE, a fresh copy of $SOURCE..."
    fi
}

# Gives a borrowed simulator back, or deletes the copy. main sets it as the EXIT trap before there is a simulator, so
# a run that is stopped while taking one doesn't leave it behind.
# shellcheck disable=SC2329
clean_up() {
    rm -f "$LOG"
    [ -n "$DEVICE" ] || return 0
    if [ -n "$IS_BORROWED" ]; then
        "$CI_SIMULATOR" checkin "$DEVICE" >/dev/null 2>&1 || true
    else
        xcrun simctl shutdown "$DEVICE" >/dev/null 2>&1 || true
        xcrun simctl delete "$DEVICE" >/dev/null 2>&1 || true
    fi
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
