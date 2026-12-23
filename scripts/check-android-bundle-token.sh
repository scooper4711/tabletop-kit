#!/usr/bin/env bash
# Fails when the token that publishes an app's Android bundle has expired, was revoked or can't see the bundle's
# repository, and warns a month before it expires. An app's appstore.yml runs it before anything goes to Apple, so
# that the run stops there and not after the upload. Specified in docs/specs/app-store-pipeline (R8).
#
# Usage: GH_TOKEN=<token> check-android-bundle-token.sh <repository> <secret>
#   <repository>   the private repository the bundles go to, as owner/name
#   <secret>       the name of the secret that holds the token, for the messages
#
# It only reads, so it proves that the token can read the repository, not that it can write there: GitHub tells
# nobody what a fine-grained token may do. macOS only (date -v).
set -euo pipefail

REPOSITORY="${1:-}"
SECRET="${2:-}"
[[ -n "$REPOSITORY" && -n "$SECRET" ]] \
    || { echo "usage: check-android-bundle-token.sh <repository> <secret>" >&2; exit 1; }
RENEW="Renew $SECRET (environment app-store) with Contents write on $REPOSITORY."
fail() { echo "::error::$*"; exit 1; }

# Without a token gh would take the login stored on the Mac, and pass.
[[ -n "${GH_TOKEN:-}" ]] || fail "$SECRET is empty or isn't there. $RENEW"

ERRORS="$(mktemp)"; trap 'rm -f "$ERRORS"' EXIT
if ! ANSWER="$(gh api --include "repos/$REPOSITORY" 2> "$ERRORS")"; then
    # gh may print hints before its own reason.
    REASON="$(grep -m 1 '^gh:' "$ERRORS" || head -n 1 "$ERRORS")"
    case "$REASON" in
        *"rate limit"*) fail "GitHub answers no more questions for now ($REASON). Try again later." ;;
        *"HTTP 401"* | *"HTTP 403"* | *"HTTP 404"*) fail "$SECRET can't read $REPOSITORY ($REASON). $RENEW" ;;
        *) fail "GitHub didn't say whether $SECRET can read $REPOSITORY (${REASON:-no reason given}). Try again." ;;
    esac
fi

# "2027-05-01 00:00:00 UTC": its date part compares as text. A token without an expiry has no such header.
EXPIRES="$(sed -n 's/^github-authentication-token-expiration: //Ip' <<< "$ANSWER" | tr -d '\r')"
if [[ -n "$EXPIRES" && "${EXPIRES:0:10}" < "$(date -u -v+30d +%F)" ]]; then
    echo "::warning::$SECRET expires $EXPIRES. $RENEW"
fi
echo "$SECRET can read $REPOSITORY; whether it can write there shows only when the bundle is published."
