#!/bin/sh
# Runs the tests with coverage, writes coverage/sonar-coverage.xml for SonarCloud, and fails when line or region
# coverage of the measured modules is below the threshold. Swift's coverage tooling does not report branch coverage;
# region coverage is the closest measure. "--files" lists each file's coverage too.
#
# Run it from the package's root folder; paths are taken from there (#86). An app keeps a scripts/coverage.sh of a few
# lines that sets its modules and test command, resolves the package, and runs this one, so its Makefile and every
# workflow call the same thing:
#
#   COVERAGE_TARGETS="PawnShopCore ItemCatalogImport" exec .build/checkouts/tabletop-kit/scripts/coverage.sh "$@"
#
# COVERAGE_TARGETS       the modules the threshold measures, space-separated (default: every module in Sources/ except
#                        one whose name ends in TestSupport). Each must match a file, or the run fails.
# COVERAGE_THRESHOLD     percent of lines and of regions (default: 80)
# COVERAGE_TEST_COMMAND  the command that runs the tests, split on spaces; the coverage flags go after it
#                        (default: swift test)
#
# The SonarCloud report covers every module in Sources/ except one whose name ends in TestSupport. Only the package's
# own Sources/ count: a dependency's, such as this kit's under .build/checkouts, never does.
set -eu

main() {
    THRESHOLD="${COVERAGE_THRESHOLD:-80}"
    # shellcheck disable=SC2086 # the command is split on spaces, on purpose, and never evaluated
    ${COVERAGE_TEST_COMMAND:-swift test} --enable-code-coverage --quiet
    BIN_PATH="$(swift build --show-bin-path)"
    PROFILE="$BIN_PATH/codecov/default.profdata"
    # The test binaries: one bundle per test target with Xcode 27's build system, else one named after the package.
    set --
    for bundle in "$BIN_PATH"/*.xctest; do
        set -- "$@" -object "$bundle/Contents/MacOS/$(basename "$bundle" .xctest)"
    done
    xcrun llvm-cov export -summary-only -instr-profile "$PROFILE" "$@" > "$BIN_PATH/coverage.json"
    mkdir -p coverage
    xcrun llvm-cov export -format=lcov -instr-profile "$PROFILE" "$@" | sonar_report > coverage/sonar-coverage.xml
    measure "$BIN_PATH/coverage.json"
}

# SonarCloud's generic coverage format, with paths relative to the package, so that the report can be read on another
# machine than the one that ran the tests.
sonar_report() {
    awk -v root="$PWD/" '
        BEGIN { print "<coverage version=\"1\">" }
        /^SF:/ {
            file = substr($0, 4)
            keep = (index(file, root) == 1)
            if (keep) file = substr(file, length(root) + 1)
            keep = keep && file ~ /^Sources\// && file !~ /^Sources\/[^\/]*TestSupport\//
            if (keep) printf "  <file path=\"%s\">\n", file
        }
        /^DA:/ && keep {
            split(substr($0, 4), parts, ",")
            printf "    <lineToCover lineNumber=\"%s\" covered=\"%s\"/>\n", parts[1], (parts[2] > 0 ? "true" : "false")
        }
        /^end_of_record/ { if (keep) print "  </file>"; keep = 0 }
        END { print "</coverage>" }
    '
}

measure() {
    /usr/bin/python3 - "$1" "$THRESHOLD" "${MODE:-}" "$PWD/Sources/" "${COVERAGE_TARGETS:-}" <<'PYTHON'
import json
import sys

report_path, threshold, mode, sources, targets = sys.argv[1:6]
threshold, targets = float(threshold), targets.split()


def module(entry):
    return entry["filename"][len(sources):].split("/")[0]


own = [entry for entry in json.load(open(report_path))["data"][0]["files"] if entry["filename"].startswith(sources)]
if targets:
    files = [entry for entry in own if module(entry) in targets]
    missing = [target for target in targets if not any(module(entry) == target for entry in files)]
    if missing:
        sys.exit(f"Coverage failed: no tested file in {', '.join(missing)}; check COVERAGE_TARGETS.")
else:
    files = [entry for entry in own if not module(entry).endswith("TestSupport")]
if not files:
    sys.exit("Coverage failed: no tested file in Sources/.")


def percent(kind):
    covered = sum(entry["summary"][kind]["covered"] for entry in files)
    count = sum(entry["summary"][kind]["count"] for entry in files)
    return 100.0 * covered / count if count else 0.0


if mode == "--files":
    for entry in sorted(files, key=lambda entry: entry["summary"]["regions"]["percent"]):
        summary = entry["summary"]
        name = entry["filename"][len(sources):]
        print(f"{summary['lines']['percent']:6.1f}% lines {summary['regions']['percent']:6.1f}% regions  {name}")

label = ", ".join(targets) if targets else "Library"
lines, regions = percent("lines"), percent("regions")
print(f"{label} coverage: {lines:.1f}% lines, {regions:.1f}% regions (threshold {threshold:.0f}%)")
sys.exit(0 if lines >= threshold and regions >= threshold else 1)
PYTHON
}

MODE="${1:-}"
main
