#!/usr/bin/env bash
# check() evals its quoted expression, so the variables in it are used, and expand, there.
# shellcheck disable=SC2016,SC2034
# Checks check-android-bundle-token.sh and publish-android-bundle.sh against a stand-in for gh (R8 and R9 in
# docs/specs/app-store-pipeline). Nothing reaches GitHub.
set -euo pipefail
cd "$(dirname "$0")/.."
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
check() { if ! eval "$2"; then echo "FAIL: $1" >&2; echo "${OUTPUT:-}" >&2; exit 1; fi; }

# The stand-in notes each call, and answers a read with $DIR/answer, or fails with $DIR/error where there is one.
# FAIL_ON names a kind of call (DELETE or create) that fails.
mkdir -p "$DIR/bin"
cat > "$DIR/bin/gh" <<'GH'
#!/bin/bash
echo "$*" >> "$STAND_IN/calls"
if [[ -n "${FAIL_ON:-}" && "$*" == *"$FAIL_ON"* ]]; then echo "gh: refused (HTTP 422)" >&2; exit 1; fi
case "$*" in
    "release create"*) cat > "$STAND_IN/notes" ;;
    *DELETE*) ;;
    *) if [[ -f "$STAND_IN/error" ]]; then cat "$STAND_IN/error" >&2; exit 1; fi; cat "$STAND_IN/answer" ;;
esac
GH
chmod +x "$DIR/bin/gh"
export PATH="$DIR/bin:$PATH" STAND_IN="$DIR" GH_TOKEN="made-up-token-value"
unset GITHUB_STEP_SUMMARY
start() { rm -f "$DIR/calls" "$DIR/notes" "$DIR/error" "$DIR/summary"; printf '%s\n' "$1" > "$DIR/answer"; }
breaks() { start ""; echo "$1" > "$DIR/error"; }

# The token check.
expiring() { start "HTTP/2.0 200 OK"$'\r\n'"Github-Authentication-Token-Expiration: $1 00:00:00 UTC"$'\r\n\r\n{}'; }
token() { OUTPUT="$(scripts/check-android-bundle-token.sh example/bundle EXAMPLE_TOKEN 2>&1)"; }

start $'HTTP/2.0 200 OK\r\n\r\n{}'
check "a token without an expiry passes, without a warning" 'token && [[ "$OUTPUT" != *"::"* ]]'
check "it says that writing isn't proven"       '[[ "$OUTPUT" == *"whether it can write"* ]]'
check "it only reads, once"                     '[[ "$(cat "$DIR/calls")" == "api --include repos/example/bundle" ]]'
expiring "$(date -u -v+31d +%F)"
check "an expiry after 30 days is no warning"   'token && [[ "$OUTPUT" != *"::"* ]]'
expiring "$(date -u -v+29d +%F)"
check "an expiry within 30 days is a warning"   'token && [[ "$OUTPUT" == "::warning::EXAMPLE_TOKEN expires "* ]]'
for status in "Bad credentials (HTTP 401)" "Resource not accessible (HTTP 403)" "Not Found (HTTP 404)"; do
    breaks "gh: $status"
    check "$status fails and says what to renew" \
        '! token && [[ "$OUTPUT" == "::error::"*"$status"*"Renew EXAMPLE_TOKEN"* ]]'
done
for status in "Server Error (HTTP 502)" "API rate limit exceeded (HTTP 403)"; do
    breaks "gh: $status"
    check "$status fails, and doesn't blame the token" \
        '! token && [[ "$OUTPUT" == "::error::"*"$status"* && "$OUTPUT" != *Renew* ]]'
done
breaks $'hint: something else to try\ngh: Bad credentials (HTTP 401)'
check "a hint before gh's reason doesn't hide it" '! token && [[ "$OUTPUT" == *"(HTTP 401)"*"Renew EXAMPLE_TOKEN"* ]]'
breaks "error connecting to api.github.com"
check "no connection fails, and says so"        '! token && [[ "$OUTPUT" == *"error connecting"*"Try again."* ]]'
start '{}'
check "an empty secret fails before gh is asked" \
    '! GH_TOKEN="" token && [[ "$OUTPUT" == *"EXAMPLE_TOKEN is empty"* && ! -e "$DIR/calls" ]]'

# Publishing.
TAG="bundle-1.2.0-345"
mkdir "$DIR/pack"
echo '{"layout": 1}' > "$DIR/pack/manifest.json"
tar -czf "$DIR/example-bundle.tar.gz" -C "$DIR/pack" manifest.json
SHA="$(shasum -a 256 "$DIR/example-bundle.tar.gz" | cut -d' ' -f1)"
publish() {
    OUTPUT="$(GITHUB_STEP_SUMMARY="$DIR/summary" scripts/publish-android-bundle.sh example/bundle "$TAG" \
        "${1:-$DIR/example-bundle.tar.gz}" "Example App" abc123 2>&1)"
}
# Usage: release <id> <draft> <asset=state>...; one release with the tag, as GitHub's API lists it.
release() {
    local id="$1" draft="$2" assets="" asset
    shift 2
    for asset in "$@"; do assets="$assets,{\"name\":\"${asset%=*}\",\"state\":\"${asset#*=}\"}"; done
    echo "{\"id\":$id,\"tag_name\":\"$TAG\",\"draft\":$draft,\"assets\":[${assets#,}]}"
}
OTHER='{"id":1,"tag_name":"bundle-1.1.0-300","draft":false,'
OTHER="$OTHER"'"assets":[{"name":"example-bundle.tar.gz","state":"uploaded"}]}'
DONE="example-bundle.tar.gz=uploaded"
read_only() { [[ "$(cat "$DIR/calls")" == "api --paginate --slurp repos/example/bundle/releases?per_page=100" ]]; }
deleted() { grep -qx "api --method DELETE repos/example/bundle/releases/$1" "$DIR/calls"; }
created() { grep -q "^release create $TAG .*/example-bundle.tar.gz --repo example/bundle --title $TAG" "$DIR/calls"; }

start "[[$OTHER]]"
check "a new tag is published"                  'publish && created && ! grep -q DELETE "$DIR/calls"'
check "the notes hold the app, commit, checksum and manifest" \
    '[[ "$(cat "$DIR/notes")" == "Example App abc123"*"SHA-256: $SHA"*"{\"layout\": 1}" ]]'
check "the summary names the tag and checksum"  '[[ "$(cat "$DIR/summary")" == *"$TAG, SHA-256 $SHA" ]]'
check "the manifest stays out of the log"       '[[ "$OUTPUT" != *layout* ]]'
start "[[]]"
check "the first release of all is published"   'publish && created'

start "[[$OTHER],[$(release 7 false "$DONE")]]"
check "a published one is left alone, also on a later page" \
    'publish && read_only && [[ "$OUTPUT" == "::warning::"*"already published"* ]]'
start "[[$(release 7 false "$DONE" extra.txt=uploaded odd.bin=starter)]]"
check "a published one with something unexpected is left alone" 'publish && read_only'
start "[[$(release 8 true),$(release 7 false "$DONE")]]"
check "a published one with a draft beside it is left alone" 'publish && read_only'

for state in starter open; do
    start "[[$OTHER,$(release 7 false "example-bundle.tar.gz=$state")]]"
    check "an archive in state $state is made again" 'publish && deleted 7 && created && ! deleted 1'
done
start "[[$(release 7 false)]]"
check "a release without its archive is made again" 'publish && deleted 7 && created'
start "[[$(release 7 true "$DONE")]]"
check "a draft is made again, even with its archive" 'publish && deleted 7 && created'

unchanged() { ! publish && read_only && [[ "$OUTPUT" == *"::error::"*"nothing was changed"* ]]; }
start "[[$(release 7 false other.txt=uploaded)]]"
check "a published one with only another asset stops it" unchanged
start "[[$(release 7 false other.txt=starter)]]"
check "a published one with only another asset, unfinished, stops it" unchanged
start "[[$(release 7 false example-bundle.tar.gz=unheard-of)]]"
check "a state nobody knows stops it"           unchanged
start "[[$(release 7 true),$(release 8 true)]]"
check "two drafts stop it"                      unchanged
start "[[$(release 7 null)]]"
check "a release that is neither draft nor published stops it" unchanged
start '["private-notes"]'
check "an answer that isn't a list of releases stops it, unquoted" 'unchanged && [[ "$OUTPUT" != *private-notes* ]]'
start ""
check "an empty answer stops it"                unchanged
for reason in "Not Found (HTTP 404)" "Server Error (HTTP 502)"; do
    breaks "gh: $reason"
    check "a failed read stops it ($reason)"    unchanged
done

start "[[$(release 7 true)]]"
check "a failed delete makes nothing"           '! FAIL_ON=DELETE publish && ! created'
start "[[]]"
check "a failed release fails the step"         '! FAIL_ON=create publish && [[ ! -e "$DIR/summary" ]]'
start "[[]]"
check "a missing archive fails before gh is asked" '! publish "$DIR/none.tar.gz" && [[ ! -e "$DIR/calls" ]]'
tar -czf "$DIR/bare.tar.gz" -C "$DIR" answer
check "an archive without a manifest fails before gh is asked" \
    '! publish "$DIR/bare.tar.gz" && [[ ! -e "$DIR/calls" ]]'
check "no token fails before gh is asked"       '! GH_TOKEN="" publish && [[ ! -e "$DIR/calls" ]]'
echo "android-bundle: all checks pass"
