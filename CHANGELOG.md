# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- `release-train.rb release <build> [ios|mac] [--apply]` puts the approved version on the App Store. Without `--apply`
  it only says what it would release

### Fixed

- On the Mac, the example text in an empty painted field is slanted, as on the iPad, so that it doesn't look typed. A
  field with a font of its own passes it: `paintedPrompt(on: skin, font: .title2)`
- On the Mac, a painted chip in a plain button takes clicks on all of it, not only on its letters

## [1.71.0] - 2026-12-28

### Added

- `ZoneSync` in TablesideSync: an app can sync zones of its own, in its own iCloud container, with the kit's engine and
  without the shared library (#279). For such a handler's status, `SyncStatusTracker`, `SyncActivity`, `SyncStateStore`
  and `SyncSettingsText.refusal` are public now

[1.71.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.71.0

## [1.70.0] - 2026-12-27

### Added

- `CreatureIcons`: an icon for a creature without art, such as a dragon, a troll or a ghost, and one for hazards. An app
  that uses it shows `CreatureIcon.credit` in About, and its Mac build copies the package's resource bundle
- `CreatureFamily` in Bestiary: what sort of creature one is, by its traits, which chooses the icon
- `PackageBundle` in TablesideShared finds a package's resource bundle, and gives nil where the app didn't ship it
- `ScaledImage` in TablesideShared: a picture from a file, data or an image source, upright and no larger than asked

[1.70.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.70.0

## [1.69.0] - 2026-12-27

### Added

- `FailedSaveOutcome` in TablesideSync: what becomes of a save iCloud didn't take, for an app with a sync engine of its own
- `TablesideSyncTestSupport`: `CloudKitSchema` compares the records an app's coder makes with its schema file in
  `Resources/CloudKit`, so what an app writes to iCloud can be checked before an upload

### Fixed

- An app says so when iCloud refuses to save some of the changes, in the shared library or in the app's own zones.
  Until now the settings said that everything was up to date
- A record iCloud refuses isn't sent over and over while the app is open. It's tried again with the next change

[1.69.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.69.0

## [1.68.0] - 2026-12-27

### Added

- `filledBar(_:scheme:)` in PaintedSkins: a navigation bar, or a Mac's window toolbar, in one color, for an app that
  fills its own

### Fixed

- Titles over a painted page stay readable after going back on iOS 18. In light mode they turned black on the dark bar

[1.68.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.68.0

## [1.67.3] - 2026-12-26

### Fixed

- An item deck sold as pictures that is read again keeps an item whose name can't be read this time, with its name and
  note. Before, the item left the library

[1.67.3]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.67.3

## [1.67.2] - 2026-12-26

### Fixed

- Imported rules text no longer says "save" or "check" twice, as in "a basic Reflex save against class DC save". This
  changes the text an app imports, and a fingerprint made of it
- A credit that ends in "et al." has one period, and two credits have the right title and year

[1.67.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.67.2

## [1.67.1] - 2026-12-26

### Fixed

- `skinnedPage(bar: .clear)` on iOS 18: the large title, the search field and the bar's buttons read on a dark page in
  light mode, where the title was black. The bar has the color of the skin's background there. iOS 26 and later are
  unchanged

[1.67.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.67.1

## [1.67.0] - 2026-12-25

### Added

- `SharedLibrary.record(_:location:)` and `draw(_:)`, the two halves of `commit`: an app can add a PDF's art on its
  main thread, which is quick, and draw the pictures elsewhere, which takes seconds. `commit` works as before

### Changed

- `SharedLibrary.commit`, `add` and `drawMissingPictures`, which syncing calls, close the library's database while
  they draw pictures and open it again to name them, so that an app suspended meanwhile holds no lock on it
- `skinnedPage(bar: .clear)` gives the page the color scheme of the skin's background, so that the large title reads in
  light mode too. An app that sets it itself can drop its line

### Fixed

- Inside a painted edge, a list that turns out shorter than it first reported no longer moves its title into the
  frame's top

[1.67.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.67.0

## [1.66.0] - 2026-12-25

### Added

- `StatNote.following(_:)`: the note after a stat, in one pair of parentheses whether or not the data brings its own
- `RulesTextConverter(localizer:embedsFrom:)` prints the entries a text embeds (`@Embed`), which were dropped before.
  `takeEmbeddedBooks()` names their books, which need a credit too, and `leftOutEmbeds` what couldn't be printed
- `EmbedRequest` reads an embed's link and options, and takes an embed out of the paragraph it is alone in
- When some of the photos or files chosen for a document can't be read, such as a photo that is still in iCloud,
  `documentCapture` asks whether to keep the other pages, and says so when none can be read. It used to leave them out
  without a word (#185)

### Changed

- `BestiaryImporter` prints embedded entries as well, so some glossary entries have text they lacked: an app's import,
  and a fingerprint made of it, changes with this version. Their books count in `ImportReport.sourceCounts`, and
  `import-report.md` lists the embeds left out

### Fixed

- An item deck sold as pictures whose card names can't be read is no longer recorded as read without any items. Reading
  such a deck again no longer takes away the items the library has, with their notes. `PawnExtractor.extract(from:)` now
  throws `PawnExtractionError.namesUnreadable`, nothing is changed, and the deck can be added again (#168)
- One book was named twice in the Open Game License notice, in two spellings
- Field Guide and Turnkeeper show the kit's own text when a PDF can't be opened, not the system's general one
- `NoticeWriter` lists a credit once when a book has it itself and a collection holds the very same one. An app's OGL
  notice gets shorter at its next import; no credit is lost
- A battle card's note after AC or HP, such as (22 with shed scales), no longer stands in two pairs of parentheses

[1.66.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.66.0

## [1.65.0] - 2026-12-25

### Added

- `PasswordNotSent`: an attempt of `KeptPassword.signIn(with:)` throws it when the password never left the device, as when it is offline. Such a try no longer uses up one of the two an app has before the user must press a button. An app that doesn't throw it keeps the count it had (#295)
- `run-ipad-uitests.sh` lists the steps that took a UI test 20 seconds or longer, after every run: test, step and seconds. `SLOW_STEP_SECONDS` sets another limit. It never changes the run's result. The list goes to the job's log, and a step can name the text a test types, so type made-up text only
- `SourceCatalog` credits every book Field Guide, Turnkeeper and Pawn Shop take rules from: 70 more, with the other
  titles the game data uses for them
- `SourceCatalog.entries(for:)`: a book printed under the ORC License and the OGL has an entry for each, and
  `NoticeWriter` names it in both notices
- `BestiaryImporter` reports the books its creatures and glossary entries come from: `ImportReport.sourceCounts`,
  for a `SourceTally`, and `unsourcedCount` for the ones that name none. `import-report.md` says how many

### Changed

- `NoticeWriter` stops with an error when a book's credit has more than 2,000 characters, and leaves the earlier files
- When the catalog lacks a book, the import's error holds an entry to fill in and names the file it goes into
- Rage of Elements is credited under the OGL, and five adventures under the ORC License, as the game data says

[1.65.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.65.0

## [1.64.2] - 2026-12-25

### Fixed

- Attribution notices hold only the credit line.

[1.64.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.64.2

## [1.64.1] - 2026-12-25

### Fixed

- `CreatureArtStore` and syncing draw and save pictures on queues of their own instead of Swift's shared threads. With all of those busy, saving a picture hung on a virtual Intel Mac with four cores; no app is known to have reached that, and a real Intel Mac is untried (#293). Calls to one store now run in the order they arrive, also when a later one is more urgent. An app that calls `SharedLibrary` itself shouldn't do so from many tasks at once: see `commit`

[1.64.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.64.1

## [1.64.0] - 2026-12-24

### Added

- `scripts/train <app> upload` and `beta` refuse to start when the app's workflow pins older kit scripts than the kit the app is built with, and name the commit to pin. `TRAIN_OLD_KIT_PIN=1` goes on anyway
- `PaizoQueue` in OrganizedPlay: the one line in which an app's calls to paizo.com's Organized Play pages wait, one at a time and half a second apart, in the order asked. A caller canceled before its turn makes no call. Turnkeeper and Chronicle Keeper each have their own; they can drop it

### Fixed

- A pawn's name printed on two lines keeps its words apart: "Small Dragon" came in as "Smalldragon". Pawns already in a library keep the name they have

[1.64.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.64.0

## [1.63.0] - 2026-12-24

### Added

- `AboutInfo` takes an optional `privacyURL`, which the About screen shows as "Privacy Policy" under its links
- The About screen on iPad and iPhone shows the app's version and build, such as "Version 1.5.0 (627)", as text that can be selected
- `Figure.printed(in:imageIndex:among:)` in ArtExtraction picks the figure on a face, by the rule the art library uses for its prints, for an app that has a face and no print
- `hasBack` on `InteractiveBattleCard(front:back:)` and `battleCardFullScreen(isPresented:front:back:)`: without a back, as for a creature without art, a card has no flip icon, and one that is turned over shows its front again

### Fixed

- `scripts/run-ipad-uitests.sh` and `scripts/run-ipad-simulator.sh` take the iPhone 18 Pro among the iPhones on the newest iOS, as they take the iPad (A16) among the iPads. Before, it was the one listed last, which changed when somebody added a simulator. `IPAD_SIMULATOR` can still name another
- `scripts/train <app> upload` and `beta` no longer take GitHub's silence, such as over its hourly limit, for a failed run: they keep asking the run itself, and once a minute instead of every 3 seconds
- `scripts/train <app> upload` names the platform that lacks a build after an upload that stopped halfway, instead of tagging it
- The App Store scripts try a request again, up to three times, when Apple refuses the key for a moment (HTTP 401). One such refusal ended Field Guide's delivery to its testers halfway

[1.63.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.63.0

## [1.62.0] - 2026-12-24

### Added

- `ActualSizePrinter` in TablesideShared prints a PDF on the iPad and iPhone at 100%, asks for the paper it was laid out for, turned for landscape pages, and can start on a chosen printer. It throws when the PDF can't be read. Mapsmith and Pawn Shop each had their own; they can drop it

### Changed

- `scripts/train <app> submit <build>` has Apple take both platforms' versions before it cuts the release branch, and sends them last. When Apple refuses, nothing is frozen and nothing is sent: `main` can still upload, and a second `submit` goes on from there. Whatever stops it, the message says what is left behind and what to do next
- The scripts give App Store Connect's reasons for a refusal in words, one per line with the record each belongs to, instead of its raw answer

### Fixed

- A pawn no longer comes in without its name because PDFKit failed once while reading its label: `PDFKitSafety` reads a selection's text once more before it gives up, for sourcebooks too

[1.62.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.62.0

## [1.61.0] - 2026-12-24

### Added

- `SettingsStorage` in TablesideShared, with `UserDefaultsStorage` for an app and `InMemorySettingsStorage` for a demo and for tests, so that they leave no file in `~/Library/Preferences`. `PageSetupStore` also takes one, as `storage:`
- `KeptPassword` in TablesideAccounts sends the password an app keeps for an account, and never again by itself once the service refused it, also not at the next launch. A password that iCloud Keychain brought after that is sent once, and one without an answer at most twice in a run. `SignInRefusals` remembers the refusal, and the new TablesideAccountsTestSupport counts what each launch sends

### Changed

- `scripts/run-ipad-uitests.sh` shows each skipped UI test with its reason, and ends with how many passed, were skipped and failed. A test that always skips looked the same as one that isn't there

[1.61.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.61.0

## [1.60.0] - 2026-12-24

### Added

- `EnricherScanner` and `EnricherMatch` in CreatureImport are public, for Field Guide's own importer

### Fixed

- An enricher whose closing bracket is missing, as in one of pf2e's hazards, is read up to the first space or tag. It stayed in the text as it was before
- In Parchment, the chosen row of a banner list, such as Field Guide's spells, has a deep red line inside its gold edge, so it stands out from its neighbors
- `scripts/run-ipad-simulator.sh` and `scripts/run-ipad-uitests.sh` leave a simulator you gave a name of its own alone while there is another one, since it may be signed in to an account. `IPAD_SIMULATOR` can still name it

[1.60.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.60.0

## [1.59.0] - 2026-12-23

### Added

- `PadLauncher` in TablesideShared is the iPad's and iPhone's `ApplicationLauncher`, as `WorkspaceLauncher` is the Mac's. Pluck and Mapsmith each had their own; they can drop it

[1.59.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.59.0

## [1.58.0] - 2026-12-23

### Added

- `WarhornName.paizoTitle(of:)` in OrganizedPlay turns an adventure's name on Warhorn ("PFS2 6-04: An Enkindled Carnival") into the title paizo.com gives it ("#6-04: An Enkindled Carnival"), as `WarhornCatalog` does for what it finds
- `SharedLibrary.save(_:chosenFor:image:)` saves custom art and chooses it for its creature in one step. Use it in place of `save(_:image:)` followed by `setCreatureArt(_:for:)`: when the app is ended between those two, the library has the art but not which creature uses it, and the other apps don't show it
- `PDFObjects` is a library product with typed wrappers for the objects Core Graphics reads from a PDF (`PDFObject`, `PDFArray`, `PDFDictionary`, `PDFStream`) and for an operator's operands (`PDFOperands`). `PageFonts` had them for itself, and Pluck had its own copy

### Fixed

- A custom image from another device arrives when the app was ended just after its change was saved. It never came before
- `PluckStatBlock.blocks(from:)` refuses stat blocks in a later format than it knows (`PluckStatBlockError.newerFormat`). It read them as format 1 before

[1.58.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.58.0

## [1.57.0] - 2026-12-23

### Added

- `PictureText`: `TextReader` finds the lines of text in a picture with the system's text recognition, each with its place and confidence. Any number of pictures can be read at once: Vision's older `VNImageRequestHandler.perform` never returns when as many reads run at once as Swift concurrency has threads. Canceling the task stops a read in the middle of a picture
- `PictureTextTestSupport`: `canReadPictures()` tells a test whether text recognition works on the machine it runs on

[1.57.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.57.0

## [1.56.0] - 2026-12-23

### Added

- `StandardPaper` in TablesideShared: the paper sizes to pick where there is no Page Setup, with their names, printable area and the default for a region. It replaces Mapsmith's `PaperChoice` and Pawn Shop's `NamedPaper`; the stored names are the same

[1.56.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.56.0

## [1.55.0] - 2026-12-23

### Changed

- On a page with a `/Rotate`, `PageFontReader.graphics` no longer matches the page's own coordinates, which PDFKit's boxes are in: it is turned so that the text reads left to right. Turn a rectangle with the new `PageFontReader.upright` before comparing it with `graphics`, or it finds no text or the wrong text. Pages that aren't turned are read as before, and so are those whose text a viewer shows sideways, so use `upright` and never the page's rotation

### Fixed

- `PageFontReader.font(at:)` finds the fonts of a page that is stored turned by 90, 180 or 270 degrees so that a viewer shows its text level, where it found none. It still takes the box as PDFKit gives it

[1.55.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.55.0

## [1.54.0] - 2026-12-23

### Added

- `check-android-bundle-token.sh` and `publish-android-bundle.sh`: an app's App Store workflow checks the token for its private Android bundle repository before anything goes to Apple, and publishes the bundle after the upload. A published bundle is never replaced

[1.54.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.54.0

## [1.53.0] - 2026-12-23

### Added

- `ArtExtractionTestSupport` can replay a pawn label that couldn't be read: `prepareArt(of:missingLabelsIn:)` reads a PDF as if the labels at those places held no text

### Fixed

- When a PDF is read again, a pawn that came in without a name because its label couldn't be read keeps its ID, tags and creatures when it turns out to be another copy of a named pawn. A saved sheet that uses it keeps finding it
- When two pieces of art turn out to be one, a name the user gave one of them stays, also when the other has only automatic tags

[1.53.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.53.0

## [1.52.0] - 2026-12-23

### Added

- `PageFonts` is a library product that reads the fonts of a PDF page's text from the page itself: `PageFontReader(page).font(at:)` gives the name, bold, italic and size of the text at a character's box. PDFKit knows a font only when it is installed, and reports any other as Helvetica without bold, so an app that tells labels or headings by their font works on one device and not on another. The code comes from Pluck

[1.52.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.52.0

## [1.51.0] - 2026-12-23

### Added

- `scripts/code-lines.rb` keeps an app's modules small enough to read: it fails when a module passes 5,000 lines of code, comments and blank lines not counted. A module already over the limit gets a ceiling in the app's `code-lines.tsv`, which it can't grow past and which comes down as it shrinks

[1.51.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.51.0

## [1.50.0] - 2026-12-23

### Added

- `PDFKitSafety` is a library product, so an app that reads PDF text itself can use the same guard: `PDFKitSafety.attributedString(of:)` returns a selection's text, or throws an error with the exception's name and reason where PDFKit would have ended the app

[1.50.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.50.0

## [1.49.2] - 2026-12-23

### Fixed

- Importing a PDF is guarded against a crash seen once while reading a pawn's label: if PDFKit can't read a label's text, that pawn comes in without a name, for you to name, instead of the app crashing. The crash couldn't be made to happen again, so the guard hasn't been seen catching it. Names and IDs already in a library are unchanged, and nothing is read again

[1.49.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.49.2

## [1.49.1] - 2026-12-21

### Fixed

- `scripts/run-ipad-uitests.sh` says why a run failed when the build failed, too: the build's errors and failed commands with the lines before them, or the log's end. Before, the heading "Why the run failed" stood over nothing

[1.49.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.49.1

## [1.49.0] - 2026-12-21

### Added

- `scripts/coverage.sh` serves the apps: run from an app's folder, it measures the modules in `COVERAGE_TARGETS` against `COVERAGE_THRESHOLD` and runs the tests with `COVERAGE_TEST_COMMAND`, so each app can replace its own copy with a few lines that call it. It reads every test bundle, and a named module with no tested file fails the run instead of passing at 100%. Only the package's own `Sources/` count, never a dependency's

[1.49.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.49.0

## [1.48.0] - 2026-12-21

### Added

- `scripts/run-ipad-simulator.sh` and `scripts/install-ipad.sh`: build an app and start it in a simulator, or install it on a connected iPad or iPhone, run from the app's folder with its project and scheme, so each app can drop its own copy. The simulator one chooses the same simulator as `run-ipad-uitests.sh`, whose choice now lives in `scripts/simulator-choice.sh` for both

[1.48.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.48.0

## [1.47.0] - 2026-12-19

### Added

- `ScrollkeeperDownloadLocation` in TablesideShared: where an app finds Scrollkeeper's downloads without asking. It finds the folder Scrollkeeper's library list names, so a download folder the user moved is found, and it looks for Scrollkeeper's folder from before the sandbox in the user's own home folder, not the app's container. It also gives a folder picker's starting place
- `PaizoRetries` in OrganizedPlay: the suite's paizo.com retry rule (at most 5 retries, after 1 to 5 seconds) with its status messages. A caller always says which failures pass, and a step that may have saved runs with `.none`

### Fixed

- `TablesideUserAgent` sends an app name with spaces as one product token: "Chronicle Keeper" goes out as "ChronicleKeeper"

[1.47.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.47.0

## [1.46.0] - 2026-12-19

### Added

- `scripts/run-ipad-uitests.sh`: `SIMULATOR_COPY=1` runs the UI tests on a simulator copy of their own even on a CI Mac with the slot hook installed, for a run outside the CI slots such as a nightly job. It replaces setting `CI_SIMULATOR=/nonexistent`, which still works

[1.46.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.46.0

## [1.45.0] - 2026-12-19

### Added

- `LatinLookalikes` in TablesideShared puts back the Latin letters text recognition swapped for Cyrillic or Greek lookalikes, as macOS 27.3 does ("ХР" for "XP"). For English printed text only: where recognized text is shown or kept, compare through it and keep the text as read

### Fixed

- Item decks printed as pictures name their items in Latin letters again where macOS 27.3 read them in Cyrillic lookalikes ("Аxе" for "Axe"), so a search for "axe" finds them. Decks read before are read again at the next launch, keeping notes and creature links

[1.45.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.45.0

## [1.44.0] - 2026-12-18

### Added
- `Figure.bounds` is public: where a figure sits on its page, to draw it back in place

[1.44.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.44.0

## [1.43.1] - 2026-12-18

### Fixed

- `scripts/run-ipad-uitests.sh` no longer takes an iOS runtime made for one device, such as `iOS-27-2-iPhone19-4`, for a newer iOS: an iPhone run picks an iPhone on plain iOS 27.2 again, not the iPhone Duo

[1.43.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.43.1

## [1.43.0] - 2026-12-18

### Added

- `TablesideUserAgent`: the suite's User-Agent, `<App>/<version> (Tableside Toolkit; +https://www.tablesidetoolkit.com)`, for a request's header or a web view's `applicationNameForUserAgent`
- `URLSessionHTTPClient(appName:)` names the app on every request it sends, as the suite asks of every request to an outside service (Warhorn, Paizo's covers)

### Deprecated

- `URLSessionHTTPClient()` and `WarhornCatalog()` without arguments: they send no app name. Use `URLSessionHTTPClient(appName:)`

[1.43.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.43.0

## [1.42.1] - 2026-12-17

### Fixed

- A document chosen from Photos or Files on iPad and iPhone reaches the app only once the picker has gone, so an alert or sheet the app presents then is no longer lost
- `scripts/restore-libraries.sh` keeps the PDFs on the Mac when it restores a backup made without them (`TABLESIDE_BACKUP_SKIP_PDFS=1`, as the nightly backups are), with their dates. It used to set them aside, so Scrollkeeper's downloads and Turnkeeper's kept forms went missing
- `scripts/run-ipad-uitests.sh` no longer picks an iPad mini because it is listed last: it takes the iPad (A16) on the newest iOS, or another iPad there, and a mini only where there is no other. It prints the simulator's name and iOS version

[1.42.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.42.1

## [1.42.0] - 2026-12-17

### Added

- `scripts/run-ipad-uitests.sh`, one UI-test runner for every app's iPad or iPhone simulator, in place of each app's own copy. A caller's `CI_SIMULATOR=/nonexistent` now takes effect, so a run on a CI Mac can use a simulator of its own
- `SkinPalette` and `Skin.palette`: the colors a painted page adds to a skin's faces, for destructive controls, a chosen chip and Starship's line under a bar, each readable at 4.5 to 1
- `paintedPage(_:)` and `paintedSheet(_:)`: paint a `Form` or `List` page or sheet in the skin, with its bar on iPad and iPhone (a `List` stays the system's on the Mac), and `@PageSkin` and `PageSkinReader` for the views on it
- Painted page controls: `paintedLabel()`, `paintedValue()`, `paintedAccent(font:)`, `paintedField()`, `paintedMenu()`, `paintedPrompt(on:)`, `paintedButton(_:)`, `paintedDanger()`, `PaintedLabeledValue`, `PaintedLevelBox`, `PaintedToggle`, `PaintedMenuTitle`, `MenuChevron` and `PaintedBarItem`, whose Cancel and Save are no longer cut short in a painted sheet's bar on iOS 26

### Fixed

- In a painted form, a row that is nothing but quiet or accent text (`quiet()`, `skinInk(_:flat:)`) takes its section's ink, not the background's, which was pale on Parchment's paper
- A sheet shown in the system's look from a painted screen (`systemLook()`) keeps the system's own colors for gray text, links and buttons, which all took the text's color
- A disabled painted button, toggle or menu keeps a readable title: it is drawn as an outline in the quiet ink of what it lies on, without its plate, where a faded plate left the title unreadable on Starship's cyan

[1.42.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.42.0

## [1.41.3] - 2026-12-15

### Fixed

- The Accounts sheet, the sign-in form and the About sheet keep the system's tint when opened from a toolbar menu, where Done and Update Password… could show white on white

[1.41.3]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.41.3

## [1.41.2] - 2026-12-15

### Changed

- The account settings' Change Password… is now Update Password… (or "Update" and the key's own name, such as Update Application Key…, for a service that uses a key): it takes in a password already changed elsewhere, and doesn't change it on the service

[1.41.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.41.2

## [1.41.1] - 2026-12-15

### Fixed

- On iPad and iPhone, the account settings' Sign In… and Change Password… form no longer closes a moment after it opens, taking the Accounts sheet with it

[1.41.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.41.1

## [1.41.0] - 2026-12-14

### Added

- `SkinStylePicker` and `SkinStyleCommands`: one Style setting (Painted or Flat) for every app with painted skins, in the Mac's View menu and the app's menu on iPad and iPhone, offered only when the painted art is all there (`SkinCatalog.offersStyle(in:)`, `SkinStyleSetting`)
- `SignInFields`: the sign-in form's fields alone, for a sign-in that is one step of a larger run the app controls (Turnkeeper's report to Paizo), where the self-closing `AccountSignInForm` mustn't be used
- `AppStorage(_: SkinStyleSetting)`: the app reads its Style with the same key and standard style the picker uses

### Changed

- `SkinStyleCommands` is available on iPad too, for an app that wants Style in its menu bar

[1.41.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.41.0

## [1.40.0] - 2026-12-14

### Added

- `TablesideAccounts`: one account settings form and sign-in form for every app that signs in to a service. Each account shows whom the app is signed in as, with Sign In…, Change Password… and Sign Out…; on the Mac in Settings, on iPad and iPhone in an Accounts sheet. The apps keep their own password checks and Keychain items

### Changed

- `Credentials` and the credential stores moved from `OrganizedPlay` to `TablesideAccounts`; `OrganizedPlay` still provides them

[1.40.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.40.0

## [1.39.0] - 2026-12-11

### Added

- `DocumentCapture`: bring a paper document into an app as one PDF, from the camera scanner (iPhone and iPad), the photo library, PDF or picture files, or a drop; pages can be added to a kept document later, and `DocumentPageView` shows it zoomable. Moved from Chronicle Keeper

[1.39.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.39.0

## [1.38.0] - 2026-12-10

### Added

- `scripts/train <app> expire <build>... [--apply]` expires the builds you name, whatever their age, and refuses, expiring nothing, when one of them is the build external testers are on, the newest build, a tester group's newest, queued for Beta App Review, unprocessed, or held by an App Store version

[1.38.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.38.0

## [1.37.0] - 2026-12-10

### Added

- A sync zone's handler can ask for its zones to be fetched again from the start, once, so records an older app version skipped reach it after an update (`zonesToRefetch`, `refetched`, `refetchFinished`; none by default)

[1.37.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.37.0

## [1.36.2] - 2026-12-10

### Changed

- Load Organized Play covers from Paizo's image buckets at Amazon, and no longer from Warhorn's image hosts, since Warhorn keeps no covers of its own

### Fixed

- Refuse a cover address that steps out of Paizo's folder on a shared image host with `.` or `..`, plain or percent-encoded

[1.36.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.36.2

## [1.36.1] - 2026-12-09

### Changed
- `scripts/train <app> expire` expires only builds older than the App Store build, and nothing while no build is on sale. It keeps the newest build of every tester group, builds queued for Beta App Review, and a build just below the Public beta build that the App Store doesn't already hold

[1.36.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.36.1

## [1.36.0] - 2026-12-09

### Fixed
- An App Store build with Xcode 27.2.0 no longer calls it a fix release of 27.2

### Changed
- `scripts/train <app> expire` also keeps the one build just below the Public beta build

[1.36.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.36.0

## [1.35.0] - 2026-12-09

### Added
- `scripts/train <app> expire [--apply]` expires TestFlight builds older than the one external testers are on

[1.35.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.35.0

## [1.34.0] - 2026-12-09

### Added
- Choose the store build's Xcode, with fix releases and an override

### Fixed
- Choose the Xcode even beside a beta of a fix release

### Changed
- Specify choosing the Xcode for store builds
- Read pictures one test at a time

[1.34.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.34.0

## [1.33.2] - 2026-12-09

### Changed
- Skip name reading where text recognition can't work
- Say how tests gate on text recognition

[1.33.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.33.2

## [1.33.1] - 2026-12-09

### Fixed
- Check every executable in the bundle for the SDK stamp
- Stamp the SDK on Mac store builds made by swift build

### Changed
- Specify the SDK stamp on Mac store builds

[1.33.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.33.1

## [1.33.0] - 2026-12-08

### Added
- Write an app's painted skins as data

### Changed
- Pin the skins' coded fields, round contrast and keep the constants
- Keep the skins' arithmetic as vectors for other readers
- Specify the painted skins' data format
- Add a weekly Dependabot schedule for the actions

[1.33.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.33.0

## [1.32.0] - 2026-12-07

### Added
- Share the level range menus
- Draw the Society emblems from OrganizedPlay
- Share the page helpers and the terminal plate's parts
- Paint Parchment in the Player Core's red and gold

### Fixed
- Declare the emblems' bundle marker once on iOS
- Find the emblems' bundle without stopping the app
- Name the recorded color scheme apart from Chronicle Keeper's
- Let an app's own copy of a page helper win
- Cap a full-screen card's scale at 1.3 on the Mac
- Keep the retired piece out of the forms group
- Keep the old list header's piece for older kits

### Changed
- Specify the shared level range menus
- Move the Society emblems' SVGs and render script from Field Guide
- Specify the Society emblems in OrganizedPlay
- Specify the shared page helpers and terminal plate

[1.32.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.32.0

## [1.31.0] - 2026-12-06

### Added
- Paint a grouped form's sections

### Fixed
- Record a form row's height again when it moves
- Draw a form section's rows from one face

[1.31.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.31.0

## [1.30.0] - 2026-12-05

### Added
- Prepare About licenses at build time

### Changed
- Specify licenses prepared at build time

[1.30.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.30.0

## [1.29.0] - 2026-12-04

### Added
- Keep the paizo.com sign-in in the Keychain
- Search Warhorn's catalog of published adventures
- Add the OrganizedPlay library with campaigns and HTTP
- Let a Mac store screenshot show panels over the window
- Take store screenshots on an iPhone Duo, and dark Mac ones

### Fixed
- Keep OrganizedPlay's cookies and cache in memory
- Refuse an unknown screenshot set before shooting any

### Changed
- List the OrganizedPlay library in the README
- Specify the shared Organized Play library
- Specify iPhone Duo store screenshots and a dark Mac option

[1.29.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.29.0

## [1.28.0] - 2026-12-02

### Added
- Fail a store build that doesn't name its iCloud containers

### Changed
- Fail a store build that doesn't name its iCloud containers

[1.28.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.28.0

## [1.27.2] - 2026-12-02

### Fixed
- Keep a banner's words on its cloth, above its point

[1.27.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.27.2

## [1.27.1] - 2026-12-02

### Fixed
- Ask for a new activity after the system ends one
- Keep the app awake while closing, and through a burst
- Keep the app running while it uses the shared library

### Changed
- Keep the app awake while it uses the shared library

[1.27.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.27.1

## [1.27.0] - 2026-12-02

### Added
- Make edges, forms, levels and standings opt-in
- Paint rows as stone, banners or hexagons
- Open a battle card full screen from a page
- Add edges, levels and standings to the painted skins
- Paint list rows, and fix ink on system controls
- Import the skins' art
- Add the painted components
- Load a skin's art, decide completeness, draw faces
- Add the Parchment and Starship tables and pieces
- Add the skins, their slots and faces
- Shade and tint pieces of art

### Fixed
- Keep a card's text in place while it is resized
- Tile rails, outline narrow panels, fit standings
- Let only a card's own page clear it
- Size standings for three across a phone
- Show a painted toggle's state, and cap tinted copies
- Run a bar's face under the status bar
- Embed profiles readable by all

### Changed
- Wrap a comment
- Say what a scrolling card's size and art rely on
- Specify opt-in groups and narrow edges
- Specify name plates, banners and popovers
- Specify edges, levels and standings
- Copy any list of pieces, with a finish and a size
- Require macOS 15 and iOS 18
- Specify the painted skins
- Add Chronicle Keeper to the toolkit's app list
- List the Mac, iPad and iPhone for the toolkit apps

[1.27.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.27.0

## [1.26.0] - 2026-11-27

### Added
- Write a pawn sheet request as a sheet file

### Changed
- Specify the pawn sheet request as a sheet file

[1.26.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.26.0

## [1.25.0] - 2026-11-26

### Added
- Add PageSetupArchive and PageSetupStore
- Give the pawn sheet request a format version

### Changed
- Specify the shared Mac page setup
- Specify the pawn sheet request's format version

[1.25.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.25.0

## [1.24.0] - 2026-11-26

### Added
- Save a creature's name with its pasted art

### Changed
- Specify the name saved with pasted art

[1.24.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.24.0

## [1.23.0] - 2026-11-26

### Added
- Add the pawn sheet request
- Show what the notices print for each entry to check

### Fixed
- Give package resource bundles the app's team
- Mark Dark Archive (Remastered) verified
- Name the product in Starfinder Player Core's reference
- Quote the two player's guides' own notices

### Changed
- Specify the pawn sheet request

[1.23.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.23.0

## [1.22.0] - 2026-11-26

### Added
- Attribute Chronicle Keeper's last 5 sources
- Attribute 9 more sources from product pages
- Attribute 16 more of Chronicle Keeper's sources
- Find more books' notices when seeding the catalog
- Credit collections such as the Pathfinder Blog by their parts
- Attribute 43 more of Chronicle Keeper's sources
- Fill catalog gaps from the books' own notices

### Fixed
- Wait for GitHub to show a new run before following it

### Changed
- Keep the attribution code within 120 columns

[1.22.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.22.0

## [1.21.0] - 2026-11-26

### Added
- List the attribution gaps and add the command-line tool
- Write the ORC and OGL notices for the sources used
- Add the source catalog for attribution notices

### Changed
- Specify source attribution

[1.21.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.21.0

## [1.20.0] - 2026-11-26

### Added
- Add the release-train command
- Add the Public beta promotion script
- Add the train's git, GitHub and store layers
- Guard store builds by the train's branch and tag

### Changed
- Specify the release train

[1.20.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.20.0

## [1.19.2] - 2026-11-25

### Fixed
- Pair old prints by name in image decks only
- Key image-deck items by their back files alone

[1.19.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.19.2

## [1.19.1] - 2026-11-24

### Fixed
- Harden the manual iPad signing from review
- Sign the iPad archive without making a certificate

### Changed
- Specify manual signing for the iPad archive

[1.19.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.19.1

## [1.19.0] - 2026-11-24

### Added
- Save art pictures at up to 2,048 pixels

[1.19.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.19.0

## [1.18.0] - 2026-11-24

### Added
- Share the sync settings section between the apps

### Changed
- Specify the shared sync settings section

[1.18.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.18.0

## [1.17.0] - 2026-11-24

### Added
- Send library backups elsewhere and leave out PDFs

### Fixed
- Prune only dated backup folders
- Back up Chronicle Keeper's library too

[1.17.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.17.0

## [1.16.0] - 2026-11-24

### Added
- Sync local builds with Development CloudKit
- Add the shared App Store pipeline scripts

### Fixed
- Stop when the profile doesn't allow the iCloud environment

### Changed
- Specify the shared App Store pipeline

[1.16.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.16.0

## [1.15.1] - 2026-11-23

### Fixed
- Count art in iCloud as available

[1.15.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.15.1

## [1.15.0] - 2026-11-23

### Added
- Tag the commit each TestFlight build came from
- Send a platform's review attachment with its push
- Add a script for Mac store screenshots

### Fixed
- Keep sync state apart per CloudKit environment

### Changed
- Specify tagging TestFlight builds
- Specify the review attachment
- Specify the Mac store screenshots

[1.15.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.15.0

## [1.14.0] - 2026-11-22

### Added
- Add store screenshots from the demo libraries

### Fixed
- Report why a store screenshot test failed
- Run deliver in a folder of its own
- Leave a record's screenshots alone when the folder is empty

### Changed
- Specify store screenshots from the demo libraries

[1.14.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.14.0

## [1.13.0] - 2026-11-21

### Added
- Send store listings and TestFlight builds from scripts

### Fixed
- Keep each platform's own listing text
- Stop a backup when macOS keeps a library folder from the terminal

### Changed
- Specify the store listing and TestFlight scripts

[1.13.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.13.0

## [1.12.0] - 2026-11-20

### Added
- Put a custom creature's name and size over its stat block
- Give custom creatures a name, game and size

### Changed
- Warn before Pawn Shop deletes a custom creature
- Specify custom pawns as custom creatures

[1.12.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.12.0

## [1.11.4] - 2026-11-19

### Fixed
- Stop remembering a file from hanging in an unsandboxed process with no desktop session, such as a CI runner

[1.11.4]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.11.4

## [1.11.3] - 2026-11-18

### Fixed
- Find item cards' names where PDFKit now puts them
- Leave out pawns shown under a cover's title
- Read a simple font's codes as single bytes

[1.11.3]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.11.3

## [1.11.2] - 2026-11-18

### Fixed
- Leave covers' and ads' pictures out of the pawns

[1.11.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.11.2

## [1.11.1] - 2026-11-18

### Fixed
- Keep pictures a failed fetch can't call unused
- Ask again for a picture that failed to download
- Send everything after a missing zone or a full iCloud
- Keep aside a record in a later format

### Changed
- Say what raising the record format asks of a version
- Start the sync engine without a flag argument

[1.11.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.11.1

## [1.11.0] - 2026-11-18

### Added
- Add iCloud entitlements to Developer ID builds
- Keep the library's pictures in iCloud
- Sync the library's zone through the engine
- Host zone handlers on one sync engine
- Add the TablesideSync target with its record coder

### Fixed
- Tell the library its iCloud account when syncing starts

### Changed
- Cover a reading refused without its asset

[1.11.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.11.0

## [1.10.0] - 2026-11-18

### Added
- Keep the sharper picture when two devices drew different ones
- Keep aside a synced record this version can't read
- Link PDFs other devices read and skip undownloaded files
- Track which pictures to upload, download and keep
- Merge library records from other devices
- Choose which library records to upload
- Add schema version 6 with the time of each edit

### Fixed
- Count no PDF another app is reading
- Tell when no picture could be drawn at all
- Apply a record deleted and saved again in one batch
- Note a picture's size only while the art still names it
- Count no PDF a watched folder only links
- Draw the other pictures when one can't be drawn
- Keep custom art's image when its staged copy is gone
- Keep the sharper picture when a Battle Card is read
- Send nothing back for a PDF this device knows less about
- Keep a row deleted here when its record is fetched again
- Draw a missing picture only under its own print's name
- Draw no more missing pictures than asked for
- Link a synced PDF whichever reader read it
- Keep a picture in use out of the cache's removals
- Settle an alias two devices hold the same way
- Change files only once a synced batch has committed
- Read one cloud record per change, not the whole table

### Changed
- Spell forever as one word and note a limit of settling
- Drop a picture check that never applied
- Correct two statements in the sync design
- Stop checking picture files once the limit is reached
- Share one SHA-256 hex helper
- Add scripts to back up and restore the apps' libraries
- Describe the picture rule and records kept aside
- Share how cloud records are read and stored
- Specify syncing the libraries through iCloud

[1.10.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.10.0

## [1.9.0] - 2026-11-17

### Added
- Merge a Battle Card with a pawn naming more of its family
- Keep tokens' back pictures in the shared library
- Keep art printed without a name in the shared library

### Fixed
- Merge a Battle Card only with the same images or colors
- Keep every product printing one picture under one name
- Keep the note of art a reread leaves without prints

### Changed
- Keep art printed without a name in the shared library

[1.9.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.9.0

## [1.8.1] - 2026-11-17

### Fixed
- Let older apps share a library a newer app changed

[1.8.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.8.1

## [1.8.0] - 2026-11-17

### Added
- Keep notes about art and move in keyed art
- Keep creature art in the shared library

[1.8.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.8.0

## [1.7.0] - 2026-11-17

### Added
- Read PDFs into the shared library with their pictures

[1.7.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.7.0

## [1.6.0] - 2026-11-17

### Added
- Add the shared library store for art and custom creatures

### Changed
- Rekey Pawn Shop's pawns in place before the move

[1.6.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.6.0

## [1.5.0] - 2026-11-17

### Added
- Derive stable art IDs from embedded pictures and names

### Changed
- Key art by picture and name
- Size custom creatures' pawns from their traits
- Spec shared art and creature libraries with stable art IDs

[1.5.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.5.0

## [1.4.1] - 2026-11-17

### Fixed
- Name Scrollkeeper's folder on the iPhone

### Changed
- Drop the AI disclosure rule from CONTRIBUTING

[1.4.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.4.1

## [1.4.0] - 2026-11-16

### Fixed
- Ask Scrollkeeper on the iPad to download the chosen title

### Changed
- Specify the iPad's download link to Scrollkeeper

[1.4.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.4.0

## [1.3.0] - 2026-11-16

### Added
- Show the About screen from the iPad's menu bar

### Changed
- Specify the About item in the iPad's menu bar

[1.3.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.3.0

## [1.2.0] - 2026-11-15

### Added
- Let an app read only Scrollkeeper's library list

### Changed
- Specify a bridge that reads only the library list

[1.2.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.2.0

## [1.1.0] - 2026-11-15

### Added
- Share the Scrollkeeper bridge in TablesideShared

### Changed
- Specify the shared Scrollkeeper bridge

[1.1.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.1.0

## [1.0.0] - 2026-11-12

### Added
- Draw the demo maps at Flip-Mat size
- Share one empty-window view between Pluck and Mapsmith
- Validate an App Store package without uploading it
- Package an app for the Mac App Store from shared scripts
- Write the demo library's PDFs

### Fixed
- Describe each demo PDF truly, and show demo art up front
- Clear the quarantine attribute before signing the App Store package
- Keep the empty-window buttons from truncating their titles
- Name the App Store icon and follow the app's system and entitlements
- Package from absolute paths, which actool needs
- Draw the demo pawns at Paizo's outline sizes
- Read pawns printed without a copyright line
- Write the same demo PDFs every time

### Changed
- use the exact Community Use notice wording
- Check what the empty window draws
- Specify the shared Mac App Store build
- Specify the demo library's PDFs

[1.0.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v1.0.0

## [0.17.0] - 2026-11-07

### Added
- Name Scrollkeeper's folders the same way in every app

### Changed
- Specify how the apps show where files are

[0.17.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.17.0

## [0.16.0] - 2026-11-07

### Added
- Add TablesideShared for the toolkit's App Group

### Changed
- Specify the Tableside Shared library
- Welcome signed commits without requiring them
- Add a contributing guide

[0.16.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.16.0

## [0.15.2] - 2026-11-06

### Fixed
- Leave pictures out of pawn labels
- Stop retrying every split of a label that isn't doubled
- Show Markdown license files as plain text in About
- Scale a full-screen card up as a whole, under no toolbar

### Changed
- Run the real-PDF tests on sample pages in CI

[0.15.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.15.2

## [0.15.1] - 2026-10-17

### Fixed
- Relink PDFs to a folder when it is watched again

### Changed
- Restore access when a folder is watched again

[0.15.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.15.1

## [0.15.0] - 2026-10-15

### Added
- Offer a spell's detail fields to other importers

[0.15.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.15.0

## [0.14.2] - 2026-10-15

### Fixed
- Describe level formulas from the entry's own level

[0.14.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.14.2

## [0.14.1] - 2026-10-15

### Fixed
- Word dice with growing bonuses, skill ranks and chosen damage types

[0.14.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.14.1

## [0.14.0] - 2026-10-15

### Added
- Offer formula wording to other importers
- Work out damage formulas and describe ones known only in play

### Changed
- Specify working out damage formulas
- Say the toolkit is Mac apps, two also on the iPad

[0.14.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.14.0

## [0.13.0] - 2026-10-15

### Added
- List the bundled licenses on the About screen

### Changed
- Specify the license texts on the About screen
- Rename the suite the Tableside Toolkit
- Name the apps and describe every library
- Call the combat tracker Turnkeeper in the changelog

[0.13.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.13.0

## [0.12.0] - 2026-10-14

### Changed
- Read the Generated folder from BESTIARY_GENERATED
- Call the combat tracker Turnkeeper

[0.12.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.12.0

## [0.11.0] - 2026-10-14

### Added
- Add an About screen with Paizo's required notices

### Changed
- Specify the shared About screen

[0.11.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.11.0

## [0.10.0] - 2026-10-14

### Added
- Draw action icons with Paizo's Pathfinder-Icons font

### Changed
- Describe the Pathfinder-Icons action font

[0.10.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.10.0

## [0.9.3] - 2026-10-13

### Fixed
- Remove the rivets behind the level on Pathfinder cards

[0.9.3]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.9.3

## [0.9.2] - 2026-10-13

### Fixed
- Key creatures by their pack's name in links

[0.9.2]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.9.2

## [0.9.1] - 2026-10-13

### Fixed
- Let taps through the card frame to links and tags

[0.9.1]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.9.1

## [0.9.0] - 2026-10-12

### Added
- Add an interactive battle card and shared art picture
- Show conditions and trait immunities on cards
- Derive trait immunities and estimate health

### Changed
- Specify condition tags, interactive cards and derived immunities

[0.9.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.9.0

## [0.8.0] - 2026-10-12

### Added
- Read item art from item decks sold as pictures

### Changed
- Name the cut-out picture apart from the image helper
- Describe reading item decks sold as pictures

[0.8.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.8.0

## [0.7.0] - 2026-10-12

### Added
- Read item art from Paizo's item decks

### Changed
- Describe reading item decks
- Read every test bundle for coverage, as Xcode 27 builds one per target

[0.7.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.7.0

## [0.6.0] - 2026-10-11

### Added
- Share the creature art store
- Register the pf2e repository's web fonts for the cards

### Changed
- Describe the shared creature art store
- Register web fonts for the cards

[0.6.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.6.0

## [0.5.0] - 2026-10-11

[0.5.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.5.0

## [0.4.0] - 2026-10-10

### Added
- Share the flow layout, template badge and signed numbers
- Copy the cards' UI art from the user's packs
- Draw battle cards in a look of their own
- Move the card text and glossary from Turnkeeper
- Move the creature import from Turnkeeper
- Move the creature model from Turnkeeper

### Changed
- Describe the battle cards
- Describe the shared creatures and their import

[0.4.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.4.0

## [0.3.0] - 2026-10-10

### Added
- Keep the art of the user's PDFs in a library
- Model the art library and its file references
- Find the PDFs of art in a folder

### Changed
- Describe the art library

[0.3.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.3.0

## [0.2.0] - 2026-10-10

### Added
- Find pawns printed without cut outlines
- Turn figures upright when drawing them
- Rebuild pawn labels from the pieces of text

### Changed
- Describe reading pawns without cut outlines

[0.2.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.2.0

## [0.1.0] - 2026-10-10

### Added
- Initial release

[0.1.0]: https://github.com/scooper4711/tabletop-kit/releases/tag/v0.1.0
