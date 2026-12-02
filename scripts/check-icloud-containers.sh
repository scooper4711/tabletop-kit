#!/usr/bin/env bash
# Fails a signed app whose Info.plist doesn't name the iCloud containers it is entitled to. The apps skip sync when the
# name is empty, so that an unsigned build doesn't crash; a store build that lost the name would upload, run and never
# sync, with nothing failing. Specified in docs/specs/library-sync.
#
# Usage: check-icloud-containers.sh <app>
#   <app>   a signed .app, iOS or Mac
#
# Each of these Info.plist keys that the app has must hold a container it is entitled to, and an app with iCloud
# containers must have at least one: TablesideSyncContainer, LoreSyncContainer, ChronicleKeeperContainer, and any in
# ICLOUD_CONTAINER_KEYS (space-separated). An app without iCloud entitlements passes.
set -euo pipefail

fail() { echo "check-icloud-containers: $*" >&2; exit 1; }

APP="${1:-}"
[[ -d "$APP" ]] || fail "usage: check-icloud-containers.sh <app>"
INFO="$APP/Contents/Info.plist"
[[ -f "$INFO" ]] || INFO="$APP/Info.plist"
[[ -f "$INFO" ]] || fail "$APP has no Info.plist"

ENTITLEMENTS="$(mktemp)"; trap 'rm -f "$ENTITLEMENTS"' EXIT
codesign -d --entitlements - --xml "$APP" > "$ENTITLEMENTS" 2>/dev/null || fail "$APP isn't signed"
# PlistBuddy, as plutil's key paths split the entitlement's name at its dots.
CONTAINERS="$(/usr/libexec/PlistBuddy -c "Print :com.apple.developer.icloud-container-identifiers" "$ENTITLEMENTS" \
    2>/dev/null | sed -n 's/^ *\(iCloud\.[^ ]*\) *$/\1/p')" || true
[[ -n "$CONTAINERS" ]] || { echo "$APP has no iCloud containers" >&2; exit 0; }

named=0
for key in TablesideSyncContainer LoreSyncContainer ChronicleKeeperContainer ${ICLOUD_CONTAINER_KEYS:-}; do
    value="$(/usr/libexec/PlistBuddy -c "Print :$key" "$INFO" 2>/dev/null)" || continue
    [[ -n "$value" ]] || fail "$key is empty in $INFO, so the app wouldn't sync; it is entitled to: $(echo $CONTAINERS)"
    grep -qxF -- "$value" <<< "$CONTAINERS" \
        || fail "$key names $value, which the app isn't entitled to: $(echo $CONTAINERS)"
    named=$((named + 1))
done
(( named > 0 )) || fail "$INFO names none of the app's iCloud containers ($(echo $CONTAINERS)), so it wouldn't sync"
echo "$APP names its iCloud containers ($named)" >&2
