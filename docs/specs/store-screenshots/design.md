# Store screenshots: design

`store-screenshots.sh` clones each simulator, erases and boots the clone, overrides its status bar, and runs
`-only-testing:<App>UITests/StoreScreenshots` with `TEST_RUNNER_SCREENSHOT_DIR` set to a scratch folder. `<App>` is the
scheme's name up to its first hyphen; `UI_TESTS` overrides it. Pictures are checked with `sips` and move into the
output folder only after every set succeeds. `SETS` names are checked before the first set is shot. `scripts/test-store-scripts.sh` covers it with stand-ins.

## Mac

`store-screenshots-mac.sh` opens the bundle with `open -a`, passing `LAUNCH_ENV` as `--env`, `OPEN_FILE` as a document
and the appearance ahead of the app's own arguments: `-NSRequiresAquaSystemAppearance YES` for light, or
`-NSRequiresAquaSystemAppearance NO -AppleInterfaceStyle Dark` for `APPEARANCE=dark`. System Events puts the window at 300,60 at
1440x900; `CLICKS` are posted as Core Graphics mouse events (AppleScript clicks don't reach SwiftUI grids). The
picture is `screencapture -l` of the window of that size, found with `CGWindowListCopyWindowInfo`, without a shadow;
with `CAPTURE=area` it is `screencapture -R300,60,1440,900`, the screen where the window is, so panels and windows over
it are in it (and so is the desktop behind the window's rounded corners).
The app is quit afterward unless `KEEP_RUNNING=1`. `scripts/test-store-scripts.sh` checks the argument handling; the
rest needs a screen.

