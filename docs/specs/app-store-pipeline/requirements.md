# App Store pipeline: requirements

Shared by the Tableside apps' manual App Store workflows.

- R1 Signing runs on a GitHub-hosted runner from an `app-store` Environment that only `main`, `release/*` branches
  and `v*` tags can use.
- R2 A build stops unless its tree is clean, its version is open, and its commit is on the branch that may build
  (`docs/specs/release-train` R1.3, R1.4):
  - R2.1 A version whose `v<version>` tag exists is closed.
  - R2.2 While no `origin/release/*` branch exists, the commit must be on `origin/main`.
  - R2.3 While one exists, the commit must be on `origin/release/<version>`, the version being
    `scripts/version.sh marketing`.
- R3 The Mac package is universal, carries the commit's build number, is signed, and names the app's bundle identifier.
  An app that syncs must have its iCloud entitlement in the signed app.
- R4 Delivery to internal testers waits until Apple has processed the build, then sets its What to Test note.
- R5 Delivery only ever adds a build to groups Apple marks as internal. It never adds one to an external group, never
  submits for beta review or App Review, and stops if the app has no internal group.
- R6 Delivery stops with the app, build and state named if processing fails or doesn't finish in time.
- R7 A store build uses the Xcode that CI's own Macs test on, so what is uploaded was built the way it was tested
  (tabletop-kit#140):
  - R7.1 The workflow names that version as major.minor (`27.2`) and builds with its newest installed fix release
    (27.2.1 over 27.2), so a fix release of Xcode, on the CI Macs or on GitHub's image, needs no change in the apps.
  - R7.2 The workflow's `xcode` input names another version to build with, for a release that can't wait until
    every app names a new one. The build then warns, naming both versions.
  - R7.3 Without such an Xcode the build stops, naming the Xcodes the runner has. A beta is never taken for a
    release.
  - R7.4 `scripts/train <app> upload` passes `TRAIN_XCODE`, when set, as that input, and leaves the input out
    otherwise.
