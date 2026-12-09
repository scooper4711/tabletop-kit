# Mac App Store build: design

`scripts/package-appstore.sh <app> <entitlements> <bundle-id>` is the one shared script. An app reaches it at
`.build/checkouts/tabletop-kit/scripts/package-appstore.sh` after `swift package resolve`, so the version of the
script follows the dependency pin.

1. Copy the app to `build/appstore/`, so the disk image's bundle stays as built.
2. Icon: `iconutil` unpacks `AppIcon.icns` into an iconset, which becomes a temporary `AppIcon.appiconset` in a
   temporary asset catalog; `actool --compile` writes `Assets.car` and an `AppIcon.icns` beside it, for the app's own
   `LSMinimumSystemVersion`. No catalog is committed in the apps.
3. `Info.plist`: `CFBundleVersion` = `BUILD_NUMBER`, `ITSAppUsesNonExemptEncryption` = false, and `CFBundleIconName`
   from actool's partial Info.plist (ITMS-90236).
3a. SDK stamp: `scripts/stamp-sdk.sh` runs on each Mach-O file in `Contents/MacOS`. It compares the binary's
   `sdk` (`xcrun vtool -show-build`) with `xcrun --sdk macosx --show-sdk-version`, and when they differ rewrites it
   with `vtool -set-build-version macos <minos> <sdk> -replace`, keeping the deployment target; every architecture of
   a universal binary gets it. It says which it did. Nested code isn't stamped: it arrives signed. After signing the
   packager reads the marks of every Mach-O executable in the bundle (`find` plus `file`, libraries left out) and
   fails on any that isn't the SDK's, telling nested code's app to stamp it before signing. An app's own `build-app.sh` may run the same script on its local builds.
4. Profile: `PROVISIONING_PROFILE` (a file) is copied to `Contents/embedded.provisionprofile`. Then `xattr -cr`
   clears the extended attributes of the whole copy, the quarantine attribute among them (ITMS-91109).
5. Entitlements: a copy of the file the app passes for this channel, with the two identifiers from `TEAM_ID` and the
   bundle ID set (replaced when the file already names them, as entitlements with iCloud do). An app whose App Store
   build drops an entitlement only its updater needs, or adds iCloud, passes a channel-specific file; the profile
   must allow everything in it.
6. `codesign` with `APP_SIGNING_IDENTITY`, then `productbuild --component <app> /Applications --sign
   INSTALLER_IDENTITY` to `build/appstore/<name>.pkg`.
7. With `VALIDATE=1`, `xcrun altool --validate-app` with the API key; `UPLOAD=1` validates, then `--upload-package`.
   The key is copied into the work folder for altool and removed afterwards.

`TRIAL=1` signs ad hoc, removes any profile the disk image build embedded, skips the installer signature, and so exercises 1-3 and 5 on any Mac,
including CI. `scripts/test-package-appstore.sh` runs a trial package of a tiny generated app and checks `Assets.car`,
the icon name, the deployment target, the SDK stamp on a universal binary marked with its deployment target, the refusal of a nested extension marked so, the plist keys, the entitlements, that no file is quarantined and the `.pkg`
payload.
