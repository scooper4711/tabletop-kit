# Organized Play: design

A library target, `OrganizedPlay`, depending only on Foundation and Security.
The files were copied from Chronicle Keeper `b0e019e`
(`ChronicleKeeperKit/Catalog` and `Networking/Credentials.swift`) and trimmed
to what doesn't depend on Chronicle Keeper's models.

- **`SocietyCampaign`.** An enum `pathfinder1`, `pathfinder2`, `starfinder1`,
  `starfinder2` with `shortName` (the Warhorn code), `init?(code:)` and
  `sortOrder` (R1). It isn't called `Campaign`, which both apps already use
  for their own models.
- **`PublishedAdventure`.** What a search returns: `campaign`, `title`,
  `code`, `levelRange: ClosedRange<Int>?`, `isRepeatable` and `coverArt`.
  Chronicle Keeper keeps its `AdventureEntry`, which classifies the adventure
  and matches it to played sessions, and builds it from this.
- **`WarhornCatalog`** (`AdventureSearching`). `adventures(matching:in:)` turns
  the text into search texts (`searchTexts(for:campaigns:)`, R2.2–R2.3), reads
  each one's pages in a task group (R2.4), and merges them: duplicates by
  campaign and title are dropped, then sorted (R2.7). Each page is a GraphQL
  `globalScenarios` query to `https://warhorn.net/graphql` (`WarhornQuery`),
  read by `WarhornPage`.
- **`WarhornScenario`.** The decoded node. `adventure` is nil for custom,
  stand-in or unknown-campaign entries (R2.5); `WarhornName.paizoTitle(of:)` rewrites
  Warhorn's name into paizo.com's spelling (R2.6). Turnkeeper matches
  paizo.com's scenario dropdown by the adventure's `code` prefix.
- **`CoverHost.isAllowed(_:)`.** The cover allowlist (R2.8).
- **`HTTPClient`.** `send(_:) async throws -> HTTPResponse` (data, status,
  final URL). `URLSessionHTTPClient` sends through a `URLSession`, by default
  its own ephemeral one with no URL cache, so a paizo.com sign-in's cookies
  stay in memory and no cookie Warhorn sets is sent elsewhere; tests use a
  stub.
- **`CatalogError`** (`operation`, `reason`) for the failures of R2.9, and
  `CatalogError.isOffline(_:)` for the `URLError` codes that mean no
  connection. What to tell the user stays with each app.
- **Credentials** (in `TablesideAccounts` since tabletop-kit#190, re-exported
  by `OrganizedPlay` with `@_exported import`). `Credentials` (email, password, `isComplete`), the
  `CredentialStore` protocol, `InMemoryCredentialStore` (an `NSLock`, R3.5)
  and `KeychainCredentialStore(server:)`: `save` deletes, then adds a
  `kSecClassInternetPassword` with `kSecAttrSynchronizable` to the
  data-protection keychain, falling back to the login keychain on
  `errSecMissingEntitlement`; `load` tries both; `delete` removes from both,
  ignoring not-found and missing-entitlement (R3.2–R3.3). `KeychainError`
  carries the operation and the `OSStatus` (R3.4). The real-Keychain test uses
  its own server name and is enabled only when `CGSessionCopyCurrentDictionary()`
  finds a desktop session.
- **Emblems.** `SocietyEmblem` (`pathfinder`, `starfinder`; `init(_:)` from a
  `SocietyCampaign`) gives `image`, a SwiftUI `Image` loaded once through
  `NSImage`/`UIImage`, since `Image(_:bundle:)` looks only in asset catalogs
  on the Mac, and `credit`, R4.3's line. The bundle is looked up softly where
  SwiftPM's accessor looks, and beside the code's own bundle for `swift test`,
  as `tabletop-kit_OrganizedPlay` (a dependency) or `TabletopKit_OrganizedPlay`
  (the root package): `Bundle.module` would stop the app when it is missing,
  and a missing bundle gives no emblem instead. The resources are
  `organized-play-pf2e` and `organized-play-sf2e` PNGs, 80 points high at 1x,
  2x and 3x, rendered from `scripts/emblems/*.svg` by
  `swift scripts/render-emblems.swift` (moved from Field Guide). They're PNGs
  rather than an asset catalog: on the hosted runner (Xcode 26.6) the Mac didn't
  find SVG image sets in a package's catalog. The bundle picks the scale, so
  Turnkeeper's copy into `Generated/Emblems` and its @2x/@3x choice go away.
  The resources make OrganizedPlay a SwiftPM resource bundle, so an app's Mac
  build must copy the `*.bundle` folders beside its executable into
  `Contents/Resources` (Field Guide's and Chronicle Keeper's `build-app.sh`
  do): without them the shipped app finds no emblem, though a local build does.
- **`PaizoQueue`** (R5.1, R5.2, R5.4; tabletop-kit#189, from Turnkeeper's
  `PaizoCallQueue` and Chronicle Keeper's `RequestGate`).
  `run(isolation:_:)` waits for the calls ahead and for what is left of the
  pause, then runs the call. It is a final class with a `Mutex`, not an actor,
  and takes the caller's isolation: a caller has its place in line before it
  first suspends, so the order asked for is kept. The lock also settles a
  cancellation that comes while a caller joins. `now` and `sleep` are passed
  in, so tests wait for nothing. A holder of several steps, such as
  Turnkeeper's sign-in, paces its own calls inside its one `run`.
- **`PaizoRetries`** (R5.3) goes around `PaizoQueue.run`, never inside it, so a
  retry's wait holds up nobody. It has no default policy or classifier.
