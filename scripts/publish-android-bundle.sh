#!/usr/bin/env bash
# Publishes an app's packed Android bundle as a release of its private bundle repository. An app's appstore.yml runs
# it after the upload to Apple. Specified in docs/specs/app-store-pipeline (R9).
#
# Usage: GH_TOKEN=<token> publish-android-bundle.sh <repository> <tag> <archive> <app> <commit>
#   <repository>   the private repository the bundles go to, as owner/name; it needs a first commit, since GitHub
#                  makes no release in an empty one
#   <tag>          the release's tag, such as bundle-1.2.0-345
#   <archive>      the packed .tar.gz, with a manifest.json at its top; its file name is the asset's name
#   <app>          the app's name, for the release's notes
#   <commit>       the app's commit the archive was packed from
#
# A published bundle is never replaced, since the Android app pins its checksum. The releases are read once:
#   published, with the archive fully uploaded     left alone, whatever else is odd about it
#   no release with the tag                        made
#   one draft, or one release whose archive is     deleted and made again. A draft counts as unpublished even with
#   missing or never finished uploading            its archive: a token that can only read doesn't see it
#   anything else, or the read failed              nothing is changed, and the script fails
set -euo pipefail

fail() { echo "::error::$*"; exit 1; }
summary() { if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then echo "- Android bundle: $*" >> "$GITHUB_STEP_SUMMARY"; fi; }

(( $# == 5 )) || fail "usage: publish-android-bundle.sh <repository> <tag> <archive> <app> <commit>"
REPOSITORY="$1" TAG="$2" ARCHIVE="$3" APP="$4" COMMIT="$5"
ASSET="$(basename "$ARCHIVE")"
# Without a token gh would take the login stored on the Mac.
[[ -n "${GH_TOKEN:-}" ]] || fail "Publishing $TAG failed: GH_TOKEN is empty."
[[ -f "$ARCHIVE" ]] || fail "Publishing $TAG failed: there is no $ARCHIVE."
MANIFEST="$(tar -xzOf "$ARCHIVE" manifest.json 2>/dev/null)" && [[ -n "$MANIFEST" ]] \
    || fail "Publishing $TAG failed: $ASSET has no manifest.json."

# What the releases with the tag come to: "published", "new", "unfinished <release id>" or "unclear". An asset is
# "uploaded" once GitHub has all of it; "starter" and "open" are the states of one that never got there.
# shellcheck disable=SC2016 # the variables are jq's
STANDING='
    [add | .[] | select(.tag_name == $tag)] as $releases
    | if any($releases[]; .draft == false and any(.assets[]; .name == $asset and .state == "uploaded")) then "published"
      elif ($releases | length) == 0 then "new"
      elif ($releases | length) > 1 then "unclear"
      else $releases[0]
        | if .draft == true
              or (.draft == false and all(.assets[]; .name == $asset and (.state == "starter" or .state == "open")))
          then "unfinished \(.id)" else "unclear" end
      end'

# The list, not `gh release view`: that one says "release not found" also when only one of its two lookups failed.
RELEASES="$(gh api --paginate --slurp "repos/$REPOSITORY/releases?per_page=100")" \
    || fail "Publishing $TAG failed: the releases of $REPOSITORY couldn't be read, so nothing was changed."
# jq's own errors can quote what it read, so they stay out of the log.
standing="$(jq -r --arg tag "$TAG" --arg asset "$ASSET" "$STANDING" <<< "$RELEASES" 2>/dev/null)" || standing="unclear"

case "$standing" in
    published)
        echo "::warning::$TAG is already published in $REPOSITORY; leaving it as it is."
        summary "$TAG was already published; left as it is"
        exit 0 ;;
    new) ;;
    unfinished\ [0-9]*)
        echo "$TAG was never fully published in $REPOSITORY; making it again."
        # By its id, so that exactly the release that was read goes. Its tag, if it has one, is used again.
        gh api --method DELETE "repos/$REPOSITORY/releases/${standing#unfinished }" \
            || fail "Publishing $TAG failed: the unfinished release couldn't be deleted." ;;
    *) fail "Publishing $TAG failed: $REPOSITORY has something unexpected under that tag, so nothing was changed." \
        "Look at its releases." ;;
esac

SHA="$(shasum -a 256 "$ARCHIVE" | cut -d' ' -f1)"
printf '%s %s\n\nSHA-256: %s\n\n%s\n' "$APP" "$COMMIT" "$SHA" "$MANIFEST" \
    | gh release create "$TAG" "$ARCHIVE" --repo "$REPOSITORY" --title "$TAG" --notes-file - \
    || fail "Publishing $TAG failed: the release couldn't be made in $REPOSITORY."
echo "Published $TAG in $REPOSITORY, SHA-256 $SHA."
summary "$TAG, SHA-256 $SHA"
