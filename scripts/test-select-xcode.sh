#!/usr/bin/env bash
# check() evals its quoted expression, so the variables in it are used, and expand, there.
# shellcheck disable=SC2016,SC2034
# Checks select-xcode.sh against a made-up /Applications of stand-in Xcodes (R7 in docs/specs/app-store-pipeline).
set -euo pipefail
cd "$(dirname "$0")/.."
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
export XCODE_APPLICATIONS="$DIR/Applications"
check() { if ! eval "$2"; then echo "FAIL: $1" >&2; exit 1; fi; }

# Usage: xcode <version> <build>; a stand-in Xcode_<version>.app whose xcodebuild reports that build.
xcode() {
    local bin="$XCODE_APPLICATIONS/Xcode_$1.app/Contents/Developer/usr/bin"
    mkdir -p "$bin"
    printf '#!/bin/sh\necho "Xcode %s"\necho "Build version %s"\n' "$1" "$2" > "$bin/xcodebuild"
    chmod +x "$bin/xcodebuild"
}
select_xcode() { GITHUB_ENV="$DIR/env" scripts/select-xcode.sh "$@" 2>&1; }
chosen() { tail -1 "$DIR/env"; }
developer_dir() { echo "DEVELOPER_DIR=$XCODE_APPLICATIONS/Xcode_$1.app/Contents/Developer"; }

xcode 26.6 17F100
xcode 27.2 27B52
xcode 27.3_beta 27C5
xcode 27.2.2_beta 27B7
OUTPUT="$(select_xcode 27.2)"
check "the version CI's Macs test on is chosen" '[[ "$(chosen)" == "$(developer_dir 27.2)" ]]'
check "it says which, and no warning" \
    '[[ "$OUTPUT" == *"Xcode 27.2 (27B52), the version"* && "$OUTPUT" != *warning* ]]'

xcode 27.2.0 27B52
OUTPUT="$(select_xcode 27.2)"
check "27.2.0 is 27.2, not a fix release of it" \
    '[[ "$(chosen)" == "$(developer_dir 27.2.0)" && "$OUTPUT" == *"Xcode 27.2.0 (27B52), the version"* ]]'
xcode 27.2.1 27B60
OUTPUT="$(select_xcode 27.2)"
check "the newest fix release is chosen"        '[[ "$(chosen)" == "$(developer_dir 27.2.1)" ]]'
check "a fix release is noted as one" \
    '[[ "$OUTPUT" == "::notice::"*"Xcode 27.2.1 (27B60), a fix release of 27.2"* ]]'
xcode 27.2.3_Release_Candidate 27B90
check "a release candidate isn't taken" \
    '[[ "$(select_xcode 27.2 >/dev/null; chosen)" == "$(developer_dir 27.2.1)" ]]'
mkdir -p "$XCODE_APPLICATIONS/Xcode_27.2.4.app"
check "a folder without xcodebuild is refused by name" \
    '! OUTPUT="$(select_xcode 27.2)" && [[ "$OUTPUT" == *"Xcode_27.2.4.app has no xcodebuild"* ]]'
rm -rf "$XCODE_APPLICATIONS/Xcode_27.2.4.app"

xcode 27.3 27C40
OUTPUT="$(select_xcode 27.2 27.3)"
check "an override chooses another version"     '[[ "$(chosen)" == "$(developer_dir 27.3)" ]]'
check "an override warns"                       '[[ "$OUTPUT" == "::warning::"*"Xcode 27.3 (27C40), an override"* ]]'
select_xcode 27.2 27.2 >/dev/null
check "an override of a version takes its fix release" '[[ "$(chosen)" == "$(developer_dir 27.2.1)" ]]'

check "a missing version is refused, naming what there is" \
    '! OUTPUT="$(select_xcode 28.0)" && [[ "$OUTPUT" == *"no Xcode 28.0"*"Xcode_27.2.1"* ]]'
check "a beta isn't taken for a release"        '! select_xcode 27.3_beta >/dev/null'
check "a full version isn't the expected one"   '! select_xcode 27.2.1 >/dev/null'
check "an override that isn't a version is refused" '! select_xcode 27.2 "27.3; rm -rf /" >/dev/null'
check "no version is refused"                   '! select_xcode >/dev/null'
check "without GITHUB_ENV it prints the choice" \
    '[[ "$(scripts/select-xcode.sh 27.2 | tail -1)" == "$(developer_dir 27.2.1)" ]]'
echo "select-xcode: all checks passed"
