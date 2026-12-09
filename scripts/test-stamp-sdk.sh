#!/usr/bin/env bash
# check() evals its quoted expression, so the variables in it are used, and expand, there.
# shellcheck disable=SC2016,SC2034
# Checks stamp-sdk.sh on generated binaries: a universal one marked with its deployment target, as swift build from
# Xcode 27 leaves it, one that is already right, and files it must refuse (R2.7 in docs/specs/appstore-build).
set -euo pipefail
cd "$(dirname "$0")/.."
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
SDK="$(xcrun --sdk macosx --show-sdk-version)"
check() { if ! eval "$2"; then echo "FAIL: $1" >&2; exit 1; fi; }
marks() { xcrun vtool -show-build "$1" | awk '$1 == "sdk" { print $2 }' | sort -u | tr '\n' ' '; }

echo 'int main(void) { return 0; }' > "$DIR/main.c"
xcrun clang -arch arm64 -arch x86_64 -mmacosx-version-min=15.0 "$DIR/main.c" -o "$DIR/right"
xcrun vtool -set-build-version macos 15.0 15.0 -replace -output "$DIR/wrong" "$DIR/right" 2>/dev/null
echo "not a binary" > "$DIR/text"
xcrun clang -arch arm64 -mmacosx-version-min=15.0 "$DIR/main.c" -o "$DIR/arm64"
xcrun clang -arch x86_64 -mmacosx-version-min=14.0 "$DIR/main.c" -o "$DIR/x86_64"
lipo -create "$DIR/arm64" "$DIR/x86_64" -output "$DIR/mixed"

check "the made-up binary starts wrong"   '[[ "$(marks "$DIR/wrong")" == "15.0 " ]]'
OUTPUT="$(scripts/stamp-sdk.sh "$DIR/wrong")"
check "both architectures get the SDK"    '[[ "$(marks "$DIR/wrong")" == "$SDK " ]]'
check "the deployment target stays"       '[[ "$(xcrun vtool -show-build "$DIR/wrong" | grep -c "minos 15.0")" == 2 ]]'
check "it says what it replaced"          '[[ "$OUTPUT" == "Stamped SDK $SDK on wrong, which said 15.0." ]]'
check "the binary still runs"             '"$DIR/wrong"'
check "no working copy is left"           '[[ ! -e "$DIR/wrong.stamped" ]]'
BEFORE="$(shasum "$DIR/right")"
OUTPUT="$(scripts/stamp-sdk.sh "$DIR/right")"
check "a right binary is left alone"      '[[ "$(shasum "$DIR/right")" == "$BEFORE" ]]'
check "it says it did nothing"            '[[ "$OUTPUT" == "SDK $SDK is already stamped on right." ]]'
check "a file without a build version is refused" '! scripts/stamp-sdk.sh "$DIR/text" 2>/dev/null'
check "no binary named is refused"        '! scripts/stamp-sdk.sh 2>/dev/null'
check "architectures needing different systems are refused" \
    '! scripts/stamp-sdk.sh "$DIR/mixed" 2>"$DIR/err" && grep -q "need different systems (14.0, 15.0)" "$DIR/err"'
echo "stamp-sdk: all checks passed"
