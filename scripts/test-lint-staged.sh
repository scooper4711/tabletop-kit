#!/usr/bin/env bash
# check() evals its quoted expression, so the variables in it are used, and expand, there.
# shellcheck disable=SC2016
# Checks lint-staged.sh, the pre-commit lint, with the real SwiftLint in a throwaway repository: it fails only for a
# staged file, follows the configuration's included folders as CI does, and fails closed when SwiftLint can't run.
set -euo pipefail
cd "$(dirname "$0")/.."
SCRIPT="$PWD/scripts/lint-staged.sh"
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
REPO="$DIR/repo" STUBS="$DIR/bin"
OUTPUT="" STATUS=0
check() { if ! eval "$2"; then echo "FAIL: $1 (exit $STATUS)" >&2; echo "$OUTPUT" >&2; exit 1; fi; }
run() { STATUS=0; OUTPUT="$(cd "$REPO" && PATH="${1:-$PATH}" "$SCRIPT" 2>&1)" || STATUS=$?; }
LONG="let probe = \"$(printf 'x%.0s' $(seq 1 130))\""

mkdir -p "$REPO/Sources/Core" "$REPO/Sources/With Space" "$REPO/UITests" "$STUBS"
cd "$REPO"
git init -q
printf 'included:\n  - Sources\nonly_rules:\n  - line_length\nline_length:\n  warning: 120\n  error: 120\n' > .swiftlint.yml
echo 'let clean = 1' > Sources/Core/Clean.swift
echo 'let other = 1' > Sources/Core/Other.swift
echo 'let spaced = 1' > "Sources/With Space/Spaced.swift"
echo 'let probe = 1' > UITests/Probe.swift
git add -A
git -c user.name=Test -c user.email=test@example.com -c commit.gpgsign=false commit -q -m start
reset() { git checkout -q -- . && git reset -q; }

echo 'let changed = 2' > Sources/Core/Clean.swift
git add Sources/Core/Clean.swift
run
check "a clean staged file passes" '[ "$STATUS" -eq 0 ]'
reset

echo "$LONG" > Sources/Core/Clean.swift
git add Sources/Core/Clean.swift
run
check "a staged file with a problem fails" '[ "$STATUS" -ne 0 ]'
check "the failure names the file" '[[ "$OUTPUT" == *"Sources/Core/Clean.swift:1:"* ]]'
reset

echo 'let changed = 2' > Sources/Core/Clean.swift
echo "$LONG" > Sources/Core/Other.swift
git add Sources/Core/Clean.swift
run
check "a problem only in an unstaged file passes" '[ "$STATUS" -eq 0 ]'
check "and says so" '[[ "$OUTPUT" == *"only in files this commit doesn'"'"'t hold"* ]]'
reset

echo "$LONG" > "Sources/With Space/Spaced.swift"
git add -A
run
check "a staged file with a space in its path and a problem fails" '[ "$STATUS" -ne 0 ]'
check "the failure names that file" '[[ "$OUTPUT" == *"With Space/Spaced.swift:1:"* ]]'
reset

echo "$LONG" > UITests/Probe.swift
git add UITests/Probe.swift
run
check "a staged file outside the configuration's included folders passes, as on CI" '[ "$STATUS" -eq 0 ]'
reset

printf '#!/bin/sh\necho called >> "%s/called"\nexit 3\n' "$DIR" > "$STUBS/swiftlint"
chmod +x "$STUBS/swiftlint"
echo 'notes' > README.md
git add README.md
run "$STUBS:$PATH"
check "with no Swift file staged it passes" '[ "$STATUS" -eq 0 ]'
check "before SwiftLint runs" '[ ! -e "$DIR/called" ]'
reset

echo 'let changed = 2' > Sources/Core/Clean.swift
git add Sources/Core/Clean.swift
run "$STUBS:$PATH"
check "a SwiftLint failure that names no file fails" '[ "$STATUS" -ne 0 ]'
reset

cp .swiftlint.yml "$DIR/config"
printf 'line_length: [\n' > .swiftlint.yml
echo 'let changed = 2' > Sources/Core/Clean.swift
git add Sources/Core/Clean.swift
run
check "a broken configuration fails" '[ "$STATUS" -ne 0 ]'
cp "$DIR/config" .swiftlint.yml
reset

mkdir -p "$DIR/bare"
for tool in git sed sort grep sh; do ln -s "$(command -v "$tool")" "$DIR/bare/$tool"; done
echo 'let changed = 2' > Sources/Core/Clean.swift
git add Sources/Core/Clean.swift
run "$DIR/bare"
check "without SwiftLint it fails" '[ "$STATUS" -ne 0 ]'
check "and says how to install it" '[[ "$OUTPUT" == *"brew install swiftlint"* ]]'
reset

echo "lint-staged: all checks pass"
