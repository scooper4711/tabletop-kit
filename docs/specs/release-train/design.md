# Release train: design

`release-train.rb` is run on the releasing Mac, from the app's checkout: signed tags need the developer's key, which
a workflow doesn't have. `public-beta.rb` runs in the app's `public-beta.yml` workflow, in the `app-store`
environment, from a checkout of this repository at a pinned commit, like the scripts of `app-store-pipeline`.

| File | What it holds |
|---|---|
| `release-train.rb` | The commands, with `status`, `upload` and `beta` themselves (`ReleaseTrain`) |
| `train_submission.rb` | `submit`: the order of its steps, and what a stop leaves behind (`TrainSubmission`) |
| `train_release.rb` | `release`: the checks, the requests and what an unclear answer says (`TrainRelease`) |
| `train_acceptance.rb` | `accept` (`TrainAcceptance`) |
| `train_repository.rb` | git: origin's branches and tags, signed tags, a commit made in a worktree |
| `train_github.rb` | `gh`: workflow runs, releases, pull requests |
| `train_kit_pin.rb` | the kit commit a workflow pins, against the one in `Package.resolved` (R2.5) |
| `train_store.rb` | App Store Connect: builds, App Store versions, review submissions |
| `changelog.rb` | The Unreleased section: read, as a note, and split (R6) |
| `public-beta.rb` | The promotion (R4.1, R4.2) |

## Reading the repository

Every command fetches first and then reads `origin/*` and tags, never the working tree (R7.2). The bundle identifier
is the `BUNDLE_ID` in `origin/main`'s `appstore.yml`. Branches and tags are pushed by commit
(`git push origin <commit>:refs/heads/release/<version>`), so no branch is checked out.

A tag that exists on the same commit is only pushed again; one on another commit stops the command (R7.1).

## Upload

`gh workflow run` prints the run it started; an older gh doesn't, and then the newest `workflow_dispatch` run of the
workflow is polled until one newer than before appears.

The run is followed with `gh run watch`, once a minute, since its own 3 seconds use up the hourly limit that all of
an account's gh commands share. It fails when the run did, but also when GitHub answers "not found", as in a run's
first moments, or 403 over that limit. So when it fails, the run is asked for its conclusion, with a pause of 5
seconds growing to a minute while there is no answer. A run without a conclusion yet is followed again. Taking a 403
for a failed upload would invite a second one while the first is still going.

After the run, the tag goes on the run's `headSha`, not on what `origin` was before: `main` may have moved between
the fetch and the dispatch.

## Submitting (R5.1 to R5.3, R5.8 to R5.10)

The calls are the ones fastlane's *deliver* makes:

1. `PATCH /v1/appStoreVersions/{id}` with `versionString`, `releaseType: MANUAL` and the build, for both platforms.
   The record is the platform's version in an editable state (`PREPARE_FOR_SUBMISSION`, the rejected states,
   `INVALID_BINARY`). The store listing push creates it; without one, `submit` stops.
2. Per platform: `POST /v1/reviewSubmissions`, and `POST /v1/reviewSubmissionItems` for the version. Then a wait for
   both versions to become `READY_FOR_REVIEW`.
3. The release branch is pushed.
4. Per platform: `PATCH /v1/reviewSubmissions/{id}` with `submitted: true`.

Apple checks a version when it is added (step 2), so a refusal comes while `main` can still upload, and a platform it
refuses stops the other from going to review alone. An unsent submission from an earlier try (`READY_FOR_REVIEW`) is
used again, unless it holds something other than this version. A version in it is left as it is: whether Apple lets
its build change there isn't known, so one with another build, name or release type stops `submit` before any change.

**Not proven yet:** that Apple refuses at the add is known from one app's first submission on 2026-12-04, which got a
409 (`STATE_ERROR.ENTITY_STATE_INVALID`) with every missing answer in its `associatedErrors`. The tests' stand-in
answers with it. If Apple refused at the sending instead, the branch would be there already, as it was before this
order. The order itself has only run against the stand-in.

An age rating answer can be empty without being missing: `kidsAgeBand`, `gracRatingClassificationNumber` and
`developerAgeRatingInfoUrl` are empty in apps that are on the App Store. A check for empty answers would refuse them.

A platform with a submission that is `WAITING_FOR_REVIEW`, `IN_REVIEW` or `UNRESOLVED_ISSUES` stops `submit`. After a
rejection the old submission is `UNRESOLVED_ISSUES`: `submit` can't resubmit it, so
that step is done by hand for now.

## Releasing (R9)

`POST /v1/appStoreVersionReleaseRequests` with the version as its `appStoreVersion` relationship. Apple's reference
says of it: "Send this request only when you're ready to publish your version. You can't cancel this request."

`release` comes before `accept`, which deletes the release branch and refuses while a platform waits for its release.

The key's role may release: Apple took the first one on 2026-12-31.

## Accepting (R5.4 to R5.7)

A version counts as released in `PROCESSING_FOR_DISTRIBUTION`, `READY_FOR_DISTRIBUTION` or `READY_FOR_SALE`, the same
states `release` skips as done. `accept` used to take `PENDING_DEVELOPER_RELEASE` too, and could then delete the branch
that `release` needs. A merge back made before Apple's answer takes away the pause its pull request gave, so the
command checks by itself. `PENDING_APPLE_RELEASE`, which no version of ours has had, is refused as well.

Every app is on both platforms, so one without the version is refused. By Apple's description, taking
an app off sale changes the app's availability and not its version's state; that hasn't been tried. If it did show
another state, `accept` would refuse, and the branch is then deleted by hand. So is the branch of a version that is
never to be released.

The steps run in order, each skipped when done: tag, GitHub release, merge back, delete the branch, next version.
The merge back comes before the next version's pull request on purpose. That pull request rewrites the Unreleased
section, and a fix's changelog line arrives through the merge: made in the other order, the two would conflict on
GitHub, which ignores `.gitattributes`' `merge=union`.

The next version is the next patch. A release with features gets its number from a pull request that raises
`VERSION` before the first upload.

## Public beta (R4)

Apple forbids `GET /v1/builds/{id}/betaGroups`, so the group's builds are listed instead. A build is submitted for
Beta App Review only when its `externalBuildState` is `READY_FOR_BETA_SUBMISSION`: a build of a version Apple already
approved goes to the testers without a submission. The tag is looked up on `origin` with `git ls-remote`, so the
workflow needs no tags in its checkout.

## Tests

`make test-scripts` runs them. The repository tests make a scratch checkout with a bare origin and sign with an SSH
key made on the spot, so they read no keychain. GitHub and App Store Connect are stand-ins that record what was
asked.
