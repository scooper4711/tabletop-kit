# Release train: requirements

How a Tableside app's version travels from `main` to the App Store, so that one commit is what the store has. Before
this, a `v*` tag opened a version and every later build shipped under its name, so the tag, the changelog and the
store build pointed at different commits.

Issues: tabletop-kit#95 (these scripts) and tabletop-kit#96 (the whole change). The build pipeline the train starts
is in `docs/specs/app-store-pipeline`.

## R1 The train
- R1.1 `VERSION` on `main` names the version being worked toward. The build number is the commit count.
- R1.2 Every upload is tagged `testflight/<version>-<build>` on the commit it was built from. The tag is signed.
- R1.3 A version that goes to App Review gets a branch `release/<version>`, cut at the submitted build. While any
  `release/*` branch exists, builds come only from that version's branch: a fix there has a lower commit count than
  `main`, and Mac build numbers may never go down.
- R1.4 `v<version>` marks the build Apple accepted, and nothing else. A version with that tag is closed: nothing is
  uploaded or submitted under it again.
- R1.5 Both platforms ship the same build under the same version, released by hand.
- R1.6 One version is with App Review at a time.

## R2 `release-train.rb upload [note]`
- R2.1 Starts the app's `appstore.yml` on `main`, or on the release branch while a version is in review (R1.3), with
  upload and delivery to the internal testers, and follows the run. Only the run itself says that it failed: while
  GitHub gives no answer, the command keeps asking for over an hour, and then says that the run may have worked.
- R2.2 The What to Test note is the one given, or else the changelog's Unreleased section (R6.2). Without either, or
  with a note over 4,000 characters, nothing is started.
- R2.3 When the run succeeds, the commit it built gets its tag (R1.2), which is pushed.
- R2.4 A build number Apple already has is not built again: the commit is only tagged. This finishes an upload whose
  tagging failed. When Apple has it for one platform only, nothing is tagged or built, and the message names the
  platform that lacks it.
- R2.5 Nothing is started when `appstore.yml` pins older tabletop-kit scripts than the kit in the app's
  `Package.resolved`, both as they are at the commit to build: such an upload would miss the scripts' fixes without
  saying so. The message names both versions and the commit to pin. A newer pin is fine. `TRAIN_OLD_KIT_PIN=1` goes
  on with the old one, and says so. `beta` does the same with `public-beta.yml` on `main`.

## R3 `release-train.rb status`
- R3.1 Says the version and where it stands: open on `main`, in review on its branch, or closed.
- R3.2 For each platform: the newest TestFlight build of the version with its internal and external states, and the
  App Store record's state and build.
- R3.3 Lists the version's uploads that have no tag.

## R4 Public beta
- R4.1 `public-beta.rb <bundle-id> <build>` adds the build, iPad and Mac, to the app's external group named
  "Public beta", and submits it for Beta App Review where Apple says the build is ready for that. It never builds or
  uploads, and never writes to another group.
- R4.2 It promotes only a build that is processed, has its tag (R1.2) and has a What to Test note, on both platforms.
  If either platform fails a check, neither is promoted.
- R4.3 `release-train.rb beta [build]` starts the app's `public-beta.yml` for a tagged build, by default the version's
  newest, and follows the run. This workflow is the only way a build reaches the external group.

## R5 App Review
- R5.1 `release-train.rb submit <build>` takes a tagged build of an open version. It attaches the build to the version
  being prepared on both platforms, names that version, sets its release to manual (R1.5), and submits both.
- R5.2 Every check comes before any change: the build is processed on both platforms and was uploaded as this
  version, each platform has a version that can be edited, and neither has a submission in progress. A version that
  an earlier `submit` added to an unsent submission counts too, if it holds this build and is released by hand.
- R5.3 Apple's own check comes before anything is frozen: both versions are added to submissions that aren't sent
  yet, then the release branch is cut at the build's commit (R1.3), and only then are both sent. A resubmitted build
  must be on the branch that is already there.
- R5.8 When `submit` stops, its message gives Apple's reasons in words, and says what is left behind: which versions
  wait at Apple unsent, whether the branch was cut, and which platform is with App Review.
- R5.9 A second `submit` of the same build goes on from there, without a second branch and without adding a version
  twice. The one exception is a stop after one platform was sent: the other is then sent by hand in App Store
  Connect, and the message names the screen and the button.
- R5.10 `submit` has no check of its own for the age rating, the content rights or App Privacy. Apple names all that
  is missing at once, and App Privacy can't be read through its API.
- R5.4 `release-train.rb accept` stops unless the version is released on both platforms with the same build. It names
  each platform that isn't, and says so when one only waits for its release (R9). There is no way around it: `accept`
  deletes the branch `release` reads.
- R5.5 It then tags that build's commit `v<version>` (signed), and creates a GitHub release with that tag, whose
  notes are the changelog's Unreleased section at that commit, and which has no files.
- R5.6 A release branch that holds commits `main` lacks gets a pull request into `main`, and `accept` stops there
  until it is merged. A branch `main` already contains is deleted.
- R5.7 Last, a pull request sets `VERSION` to the next patch version and splits the changelog (R6.3).

## R6 The changelog
- R6.1 An app's `CHANGELOG.md` has an `## [Unreleased]` section that describes the build at that commit.
- R6.2 As a What to Test note the section is plain text ("Added:" for "### Added"), cut at a line end to fit 4,000
  characters.
- R6.3 On acceptance, the entries that were in the section at the `v*` commit move under `## [<version>] - <date>`,
  with the link to the release. Entries merged during the review stay under Unreleased.

## R8 `release-train.rb expire [--apply]`
Old TestFlight builds are expired so testers see only what is worth testing (Stephen, 2026-12-09: "do it").
- R8.1 On each platform the command keeps the newest processed build external testers are on (external state
  `IN_BETA_TESTING`), or, when there is none, the newest one Apple approved (`BETA_APPROVED`): approved may not yet
  mean installable, so it never displaces a build in testing. It also keeps the one processed build just below that
  one, to go back to (Stephen, 2026-12-09: "one build below it"), not counting a build an App Store version holds,
  which is kept anyway (Stephen, for Mapsmith: expire "up to and including 189", keeping 210 below the store's 218).
- R8.2 It expires only processed builds older than the App Store's build, the build of the version on sale
  (`READY_FOR_SALE` or `READY_FOR_DISTRIBUTION`), and none at all while no version is on sale (Stephen, 2026-12-09:
  "We shouldn't expire anything currently in a testers hand, or that we're queuing up. We're doing this to clear out
  the builds that were leading up to the App Store release."). Of those it keeps the newest unexpired build each beta
  group, internal or external, has, and the newest build of all, which every group with access to all builds has
  (testers' hands); every build waiting for or in Beta App Review, and every build not yet processed (queued); and
  every build attached to any App Store version of the app, whatever that version's state.
- R8.3 Without `--apply` it prints, per platform, the build it keeps for external testers, the one below it, and
  the builds it would expire, "older than the App Store build N", and changes nothing. With `--apply` it expires
  them, then says what it expired. That can't be undone, so `--apply` runs only on Stephen's word for that app, each
  time, like `beta`, `submit` and `accept`.
- R8.4 When a platform has no build that external testers can install (a new version's first build still waiting
  for Beta App Review, say), it refuses before expiring anything on either platform, so testers are never left
  with nothing to install.
- R8.5 Apple's help says an expired build "no longer allows internal and external testers to install it" and says
  nothing about the App Store. Apple expires every TestFlight build after 90 days while apps stay on sale on the
  same builds, which suggests the store is untouched, but R8.2 keeps every build an App Store version holds, so the
  command doesn't depend on that.
- R8.6 `submit <build>` takes any tagged build of the open version, and whether an expired build can still go to App
  Review is the open question of R8.5. So submit before expiring, or submit only the kept build or a newer one.
  Since R8.2 expires only builds older than the App Store's, and a build to submit is newer than that, this can
  hardly arise.
- R8.7 `expire <build>... [--apply]` expires the builds named instead, on every platform that has them, whatever
  their age, with no build kept below the Public beta build (Stephen, 2026-12-10, after the age rules kept Field
  Guide's 417 below 469, both older than the store's 524: "Add expire <build>"). It still never expires a build in
  testers' hands or queued: it refuses, expiring nothing on either platform, when a named build is the one external
  testers are on, waits for or is in Beta App Review, is the newest build, is a tester group's newest, isn't
  processed, or is held by an App Store version, when no platform has it, or as in R8.4. Without `--apply` it prints
  what it would expire; `--apply` runs only on Stephen's word, as in R8.3. A named build newer than the store's
  may be one to submit, so R8.6 applies to it.

## R9 `release-train.rb release <build> [ios|mac] [--apply]`
An approved version waits for its release by hand (R1.5). This is that release, without App Store Connect's button
(Stephen, 2026-12-31: "Do it.").
- R9.1 It releases one build of the version under review, the one `release/<version>` names, on both platforms or on
  the one named. The build has its tag (R1.2) and is on that branch.
- R9.2 Every check comes before the first request: each platform asked for is `PENDING_DEVELOPER_RELEASE` with exactly
  this build. If one isn't, nothing is released on either.
- R9.3 A platform that is on sale or being put there with this build is reported and skipped.
- R9.4 Without `--apply` it prints app, platform, version, build and state, and the request it would send, and changes
  nothing. An option it doesn't know is refused, so a mistyped one never counts as less than it was meant to say.
- R9.5 Apple can't take a release back. So a request that fails, or whose answer is lost, isn't sent again: the
  message gives Apple's reason and the state read afterward, and the other platform isn't sent. The one exception is
  the client's own retry after a 401, which Apple gives without looking at the request.
- R9.6 After the release it prints `status`. `--apply` runs only on Stephen's word for that app, version and build.

## R7 Safety
- R7.1 Every command can be run again after it stopped halfway: a step that is done is skipped.
- R7.2 The commands never change the checkout's working tree or branch, which other work may be using. The commit
  for R5.7 is made in a worktree of its own.
- R7.3 The App Store Connect key comes from `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_FILE`, as for every script.
- R7.4 Submitting and releasing stay a person's decision: nothing here runs `submit`, `release` or `accept` on its
  own.
