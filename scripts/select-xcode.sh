#!/usr/bin/env bash
# Chooses the Xcode a store build uses: the newest fix release of the version CI's own Macs test on (27.2 takes 27.2,
# 27.2.1, ...), or, with an override, another version, with a warning. Sets DEVELOPER_DIR for the job's later steps
# through GITHUB_ENV, or prints it without one. Specified in docs/specs/app-store-pipeline (R7).
#
# Usage: select-xcode.sh <version> [override]
#   <version>    the Xcode version CI's Macs test on, major.minor, such as 27.2
#   [override]   another version to build with, such as 27.3 or 27.2.1, given through the workflow's xcode input:
#                for a release that can't wait for every app's <version> to change
# XCODE_APPLICATIONS   where the Xcodes are (default /Applications, where GitHub's images keep Xcode_<version>.app)
set -euo pipefail

fail() { echo "::error::select-xcode: $*" >&2; exit 1; }

EXPECTED="${1:-}"
OVERRIDE="${2:-}"
APPLICATIONS="${XCODE_APPLICATIONS:-/Applications}"
[[ "$EXPECTED" =~ ^[0-9]+\.[0-9]+$ ]] || fail "usage: select-xcode.sh <major.minor> [override]"
[[ -z "$OVERRIDE" || "$OVERRIDE" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]] || fail "the override '$OVERRIDE' isn't a version"

# The installed Xcodes of a version and its fix releases, newest last; betas (Xcode_27.3_beta.app) don't match.
installed() {
    local version="$1" app name
    for app in "$APPLICATIONS"/Xcode_"$version".app "$APPLICATIONS"/Xcode_"$version".[0-9]*.app; do
        [[ -d "$app" ]] || continue
        name="${app##*/Xcode_}"
        if [[ "${name%.app}" =~ ^[0-9.]+$ ]]; then echo "${name%.app}"; fi
    done | sort -V
}

available() {
    find "$APPLICATIONS" -maxdepth 1 -name 'Xcode_*.app' -exec basename {} .app \; 2>/dev/null | sort -V | tr '\n' ' '
}

wanted="${OVERRIDE:-$EXPECTED}"
version="$(installed "$wanted" | tail -1)"
[[ -n "$version" ]] || fail "no Xcode $wanted on this machine; it has: $(available)"
developer_dir="$APPLICATIONS/Xcode_$version.app/Contents/Developer"
[[ -x "$developer_dir/usr/bin/xcodebuild" ]] || fail "Xcode_$version.app has no xcodebuild"
build="$("$developer_dir/usr/bin/xcodebuild" -version | awk '/Build version/ {print $3}')"

if [[ -n "$OVERRIDE" ]]; then
    echo "::warning::Building with Xcode $version ($build), an override: CI's Macs test on Xcode $EXPECTED"
elif [[ "${version%.0}" != "$EXPECTED" ]]; then  # GitHub's images also name 27.2 as Xcode_27.2.0.app
    echo "::notice::Building with Xcode $version ($build), a fix release of $EXPECTED"
else
    echo "Building with Xcode $version ($build), the version CI's Macs test on."
fi
if [[ -n "${GITHUB_ENV:-}" ]]; then
    echo "DEVELOPER_DIR=$developer_dir" >> "$GITHUB_ENV"
else
    echo "DEVELOPER_DIR=$developer_dir"
fi
