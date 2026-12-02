#!/usr/bin/env bash
# Checks check-icloud-containers.sh on tiny generated apps, signed ad hoc with made-up entitlements.
set -euo pipefail
cd "$(dirname "$0")/.."
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
SUITE="iCloud.io.example.suite"

# An app whose Info.plist has `$2` as its keys, signed with containers `$3` (none when empty); `$1` names it.
make_app() {
    local app="$DIR/$1.app" containers=""
    mkdir -p "$app"
    cp /usr/bin/true "$app/$1"
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>CFBundleExecutable</key>%s%s%s' \
        "<string>$1</string><key>CFBundleIdentifier</key><string>io.example.$1</string>" "$2" '</dict></plist>' \
        > "$app/Info.plist"
    for container in $3; do containers="$containers<string>$container</string>"; done
    if [[ -n "$3" ]]; then
        printf '%s%s' '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>' \
            "<key>com.apple.developer.icloud-container-identifiers</key><array>$containers</array></dict></plist>" \
            > "$DIR/$1.entitlements"
        codesign --force --sign - --entitlements "$DIR/$1.entitlements" "$app" 2>/dev/null
    else
        codesign --force --sign - "$app" 2>/dev/null
    fi
    echo "$app"
}
passes() { if ! scripts/check-icloud-containers.sh "$2" 2>/dev/null; then echo "FAIL: $1 should pass" >&2; exit 1; fi; }
fails() { if scripts/check-icloud-containers.sh "$2" 2>/dev/null; then echo "FAIL: $1 should fail" >&2; exit 1; fi; }
key() { echo "<key>$1</key><string>$2</string>"; }

passes "entitled and named" "$(make_app Named "$(key TablesideSyncContainer "$SUITE")" "$SUITE")"
passes "two containers, the suite's named" \
    "$(make_app Two "$(key TablesideSyncContainer "$SUITE")" "iCloud.io.example.own $SUITE")"
passes "an app's own key" "$(make_app Lore "$(key LoreSyncContainer iCloud.io.example.lore)" iCloud.io.example.lore)"
passes "no iCloud entitlements" "$(make_app Plain "$(key TablesideSyncContainer "")" "")"
fails "entitled and the name empty" "$(make_app Empty "$(key TablesideSyncContainer "")" "$SUITE")"
fails "entitled and no key" "$(make_app Unnamed "" "$SUITE")"
fails "named but not entitled" "$(make_app Other "$(key TablesideSyncContainer iCloud.io.example.other)" "$SUITE")"
fails "an unsigned app" "$(mkdir -p "$DIR/Bare.app" && echo '<plist version="1.0"><dict/></plist>' \
    > "$DIR/Bare.app/Info.plist" && echo "$DIR/Bare.app")"
ICLOUD_CONTAINER_KEYS="OwnContainer" passes "a key given by the app" \
    "$(make_app Own "$(key OwnContainer iCloud.io.example.own)" iCloud.io.example.own)"
echo "check-icloud-containers: all checks pass"
