# UI tests: design

The apps run `run-ipad-uitests.sh` from `.build/checkouts/tabletop-kit`, the version in `Package.resolved`, as they
run `archive-ios.sh`: from their root folder, after `swift build` or `swift test` has checked the kit out. A fix to it
reaches an app with a kit release and a dependency update.

- What differs per app is an argument: the project, scheme and UI-test target, then `xcodebuild` arguments such as
  `CODE_SIGNING_ALLOWED=NO`, `TABLESIDE_SYNC_CONTAINER=` and `-skipPackageUpdates`. A check of the app's own data
  before the run (Field Guide's `Generated/`) stays in the app's Makefile.
- The simulator is looked up in `xcrun simctl list devices available --json`, as the apps' `*simulator-id.sh` do.
  A mini comes last because an app may lay itself out differently at its width, and the list's order isn't fixed:
  it changed on a CI Mac. The iOS version goes before the iPad (A16)'s name, so an old A16 never moves the tests to
  an old iOS. The iPhone 18 Pro is preferred in the same way, since a narrow iPhone SE, added for tests of its width,
  came last in a Mac's list and took its place.
- The CI slot hook is toolkit-ci-runner's `/usr/local/libexec/ci-slots/simulator.sh`: `checkout <udid>` prints the
  slot's simulator (nothing: no slot, so a copy is made) and `checkin <udid>` resets it. An EXIT trap gives back or
  deletes the simulator, and an INT/TERM trap turns a signal into an exit so that trap runs (R3.1). Both are set
  before a simulator is taken.
- `ONLY`'s names are split on spaces with globbing off, so `Layout*` reaches xcodebuild as written.
- `scripts/test-run-ipad-uitests.sh` (`make test-scripts`) checks it against stand-ins for `xcrun`, `xcodebuild` and
  the hook on `PATH`; it never creates or boots a simulator.
- `slow-steps.rb` reads the result bundle with `xcrun xcresulttool get test-results`, the tests first and then the steps
  of each that took as long as a slow step, the longest first, so that little is missed when the time runs out. Its
  JSON has a step's start but no end. Reading it (`SlowSteps`) is apart from asking for it (`ResultBundle`), so
  `scripts/test-slow-steps.rb` (`make test-train-scripts`) needs no Xcode. It keeps to macOS's own Ruby 2.6.
