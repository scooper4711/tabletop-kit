# App Store pipeline: design

Each app's `.github/workflows/appstore.yml` checks out this repository at a pinned commit and runs these scripts, so a
fix to them doesn't need a kit release or a change to the app's `Package.resolved`. The exception is the iPad archive:
the apps' `make ipad-archive` runs `archive-ios.sh` from `.build/checkouts/tabletop-kit`, the version in
`Package.resolved`, so a fix there reaches the pipeline only with a kit release and a dependency update.

- `add-store-signing.sh` loads the certificates into a temporary keychain and writes the profile and API key to the
  runner's temporary folder. It loads no iOS profile: `archive-ios.sh` gets those from the API (store-listing R3.5).
- `check-store-release.sh` holds the source and package guards (R2, R3).
- `check-android-bundle-token.sh` and `publish-android-bundle.sh` hold R8 and R9; packing stays in each app. Both
  refuse an empty `GH_TOKEN`, since `gh` would fall back on a stored login. Publishing reads the repository's list of
  releases, drafts included, in one call, and decides from that. `gh release view` asks twice, for a published
  release and for a draft, and can say "release not found" when one of the two only failed. It deletes by the
  release's id and not with `gh release delete --cleanup-tag`, which fails on a draft whose tag was never made.
- `testflight-internal.rb` and `ios-store-profiles.rb` talk to the App Store Connect API with Ruby's standard
  library, through `app_store_connect_client.rb`. A group is used only when its `isInternalGroup` attribute is true
  (R5). Groups with access to all builds get the build from Apple, so it adds the build only to the others.
- The client signs a new token for every request, so none runs out while a script waits for Apple. A 401 is still tried
  again three times, after 5, 15 and 30 seconds, whatever the request: on 2026-12-24 Apple refused one `PATCH` in the
  middle of a delivery that took under three minutes, which left the Mac's build without its note and the upload
  without its tag. The cause at Apple's end isn't known. Other refusals aren't tried again.
  A token is also dated a minute back, in case the machine's clock runs ahead of one of Apple's servers (Maud's guess
  at the cause, not proven). It lives 16 minutes by its own dates, under the 20 that Apple allows.
