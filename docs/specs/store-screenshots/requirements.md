# Store screenshots: requirements

Each app's App Store screenshots are made from its demo library by one command, at sizes App Store Connect accepts.

- R1.1 `scripts/store-screenshots.sh <project> <scheme> <out-dir>` runs the app's `StoreScreenshots` UI test class on
  an iPhone 18 Pro (6.3-inch; App Store Connect refused this project's 6.9-inch set), an iPhone Duo (its main
  screen) and an iPad Pro 13-inch. `SETS` picks some of them.
- R1.2 Pictures land in `<out-dir>` as `iphone-<n>-<name>.png`, `iphone-duo-<n>-<name>.png` and
  `ipad-<n>-<name>.png`. A run replaces the old pictures of the sets it made, and only those.
- R1.3 Each run uses a fresh copy of the simulator, which is deleted afterward, so saved app state can't reach a picture.
- R1.4 The status bar shows a fixed time and full signal and battery.
- R1.5 A failed test or a picture of the wrong size stops the script and leaves `<out-dir>` as it was.

## Mac

- R2.1 `scripts/store-screenshots-mac.sh <app-bundle> <out-file.png> [launch-argument...]` launches a built Mac app,
  sizes its window to 1440x900, saves a picture of that window, and quits the app.
- R2.2 The app opens in the light appearance, or the dark one with `APPEARANCE=dark`, whatever the Mac is set to,
  and the pointer is moved off the window, so no control looks hovered.
- R2.3 `LAUNCH_ENV`, `OPEN_FILE`, `CLICKS` and `BEFORE_CAPTURE` stage what the picture shows: environment variables,
  a document, real mouse clicks at window-relative points, and an AppleScript run in System Events.
- R2.4 It needs a desktop session with Screen Recording and Accessibility for the terminal, so it runs on a Mac
  someone is logged in to, never on the CI mini. It refuses to run when the app is already open, which could be
  someone's own copy.
- R2.5 With `CAPTURE=area` the picture is the screen where the window is, so the panels, sheets and other windows
  over it (a print panel, a Settings window moved there) are in it.
