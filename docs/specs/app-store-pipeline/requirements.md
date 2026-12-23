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
- R8 An app that publishes a bundle for its Android app checks the bundle token before anything goes to Apple
  (`check-android-bundle-token.sh`, tabletop-kit#239):
  - R8.1 An empty secret, a token that has expired or was revoked, and one that can't see the bundle repository stop
    the run, naming the secret to renew. A failure of GitHub's own stops it too, without blaming the token.
  - R8.2 A token that expires within 30 days is a warning.
  - R8.3 The check only reads. It says that this doesn't prove the token can write.
- R9 After the upload, the app publishes its packed bundle as a release of its private bundle repository
  (`publish-android-bundle.sh`, tabletop-kit#239):
  - R9.1 A published release whose archive is fully uploaded is never deleted or changed, whatever else is odd about
    it: the Android app pins its checksum.
  - R9.2 A draft, or a published release whose archive is missing or never finished uploading, is deleted and made
    again. A draft counts as unpublished even with its archive, since a token that can only read doesn't see it.
  - R9.3 A failed read, or anything the script doesn't know, stops it with nothing changed.
  - R9.4 The notes hold the app, its commit, the archive's SHA-256 and its manifest. Neither the token nor what the
    archive holds is ever in the output, since the apps' logs are public.
