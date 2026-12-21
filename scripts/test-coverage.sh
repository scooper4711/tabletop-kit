#!/usr/bin/env bash
# check() evals its quoted expression, so the variables in it are used, and expand, there.
# shellcheck disable=SC2016,SC2034
# Checks coverage.sh against stand-ins for swift and xcrun, so no test runs (#86). It runs from a stand-in package
# folder outside the kit, as an app runs it, with a dependency's file and a TestSupport module in the coverage data.
set -euo pipefail
cd "$(dirname "$0")/.."
SCRIPT="$PWD/scripts/coverage.sh"
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
APP="$DIR/app" BIN="$DIR/app/.build/debug" CALLS="$DIR/calls"
check() { if ! eval "$2"; then echo "FAIL: $1" >&2; echo "$OUTPUT" >&2; cat "$CALLS" >&2 2>/dev/null || true; exit 1; fi; }
called() { grep -qF -- "$1" "$CALLS"; }
mkdir -p "$DIR/bin" "$BIN/codecov" "$BIN/CoreTests.xctest" "$BIN/ImportTests.xctest" "$APP/scripts"
cat > "$DIR/bin/swift" <<'STUB'
#!/bin/sh
echo "swift $*" >> "$CALLS"
[ "$1 $2" = "build --show-bin-path" ] && echo "$BIN"
exit 0
STUB
cat > "$DIR/bin/xcrun" <<'STUB'
#!/bin/sh
echo "xcrun $*" >> "$CALLS"
case " $* " in
    *" -summary-only "*) sed "s|ROOT|$APP|g" "$SUMMARY" ;;
    *" -format=lcov "*) sed "s|ROOT|$APP|g" "$LCOV" ;;
esac
STUB
printf '#!/bin/sh\necho "run-tests $*" >> "$CALLS"\n' > "$APP/scripts/run-tests.sh"
chmod +x "$DIR/bin/"* "$APP/scripts/run-tests.sh"
# Usage: file <path> <lines covered> <regions covered>, of 10 each.
file() {
    printf '{"filename": "%s", "summary": {"lines": {"covered": %s, "count": 10, "percent": %s},' "$1" "$2" $(($2 * 10))
    printf ' "regions": {"covered": %s, "count": 10, "percent": %s}}}' "$3" $(($3 * 10))
}
{
    printf '{"data": [{"files": ['
    file ROOT/Sources/Core/A.swift 9 9; printf ','
    file ROOT/Sources/Import/B.swift 5 5; printf ','
    file ROOT/Sources/CoreTestSupport/Fake.swift 0 0; printf ','
    file ROOT/.build/checkouts/tabletop-kit/Sources/Kit/C.swift 0 0
    printf ']}]}\n'
} > "$DIR/summary.json"
cat > "$DIR/coverage.lcov" <<'LCOV'
SF:ROOT/Sources/Core/A.swift
DA:1,3
DA:2,0
end_of_record
SF:ROOT/Sources/CoreTestSupport/Fake.swift
DA:1,0
end_of_record
SF:ROOT/.build/checkouts/tabletop-kit/Sources/Kit/C.swift
DA:1,0
end_of_record
LCOV
export PATH="$DIR/bin:$PATH" CALLS BIN APP SUMMARY="$DIR/summary.json" LCOV="$DIR/coverage.lcov"
unset COVERAGE_TARGETS COVERAGE_THRESHOLD COVERAGE_TEST_COMMAND
# Usage: run [args...]; runs the script in the stand-in package folder, keeping its output and status.
run() {
    : > "$CALLS"
    STATUS=0
    OUTPUT="$(cd "$APP" && "$SCRIPT" "$@" 2>&1)" || STATUS=$?
}

COVERAGE_THRESHOLD=70 run
check "with no targets it measures every module but TestSupport, and only the package's own Sources" \
    '[[ $STATUS == 0 && "$OUTPUT" == *"Library coverage: 70.0% lines, 70.0% regions (threshold 70%)"* ]]'
check "it runs the tests with coverage in the package folder" 'called "swift test --enable-code-coverage --quiet"'
check "it reads every test bundle" 'called "-object $BIN/CoreTests.xctest/Contents/MacOS/CoreTests -object $BIN/ImportTests"'
XML="$(cat "$APP/coverage/sonar-coverage.xml")"
check "the Sonar report has the package's file, with paths from its root" \
    '[[ "$XML" == *"<file path=\"Sources/Core/A.swift\">"* && "$XML" == *"lineNumber=\"2\" covered=\"false\""* ]]'
check "and leaves out TestSupport and the dependency" '[[ "$XML" != *TestSupport* && "$XML" != *tabletop-kit* ]]'
run
check "below the threshold, 80 by default, it fails" '[[ $STATUS == 1 && "$OUTPUT" == *"(threshold 80%)"* ]]'
COVERAGE_TARGETS="Core" run
check "COVERAGE_TARGETS measures only those modules, under their names" \
    '[[ $STATUS == 0 && "$OUTPUT" == *"Core coverage: 90.0% lines, 90.0% regions"* ]]'
COVERAGE_TARGETS="Core Imports" run
check "a target that matches no file fails, by name, instead of passing" \
    '[[ $STATUS == 1 && "$OUTPUT" == *"no tested file in Imports"* ]]'
COVERAGE_TARGETS="Kit" run
check "a dependency's module is not the package's" '[[ $STATUS == 1 && "$OUTPUT" == *"no tested file in Kit"* ]]'
SUMMARY="$DIR/empty.json"; echo '{"data": [{"files": []}]}' > "$SUMMARY"; run; SUMMARY="$DIR/summary.json"
check "no tested file at all fails" '[[ $STATUS == 1 && "$OUTPUT" == *"no tested file in Sources/"* ]]'
COVERAGE_TARGETS="Core Import" COVERAGE_THRESHOLD=50 run --files
check "--files lists each file too" '[[ $STATUS == 0 && "$OUTPUT" == *"50.0% regions  Import/B.swift"* ]]'
COVERAGE_TEST_COMMAND="scripts/run-tests.sh --parallel" COVERAGE_THRESHOLD=70 run
check "COVERAGE_TEST_COMMAND runs the tests, with the coverage flags after it" \
    'called "run-tests --parallel --enable-code-coverage --quiet" && ! called "swift test"'
echo "coverage: all checks passed"
