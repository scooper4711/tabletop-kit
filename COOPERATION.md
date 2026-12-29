# How the Tableside Toolkit apps cooperate

This is the one place that describes what the apps hand to each other: files, links, the shared library and iCloud. Each
app's own `ARCHITECTURE.md` links here. The kit itself is in [ARCHITECTURE.md](ARCHITECTURE.md).

## In short

Every app works alone, and gains something when another one is installed. Scrollkeeper shares the PDFs it downloads.
Pawn Shop, Turnkeeper and Field Guide keep one library of art together, on the device and in iCloud. Pluck and
Turnkeeper hand single things over when the user asks. Chronicle Keeper takes nothing from the others while it runs,
and the Android apps get their data when they are built.

## Who gives what to whom

### On one device

Scrollkeeper gives, and five apps take. An arrow means "gives to".

```mermaid
flowchart TB
    SK["Scrollkeeper"]
    MS["Mapsmith"]
    PL["Pluck"]
    SA["Pawn Shop, Turnkeeper, Field Guide"]
    SK -->|"list and PDFs"| MS
    SK -->|"list and PDFs"| PL
    SK -->|"PDFs with art"| SA
```

Field Guide also reads Scrollkeeper's list, to know which books the user owns.

The hand-offs that the user starts are fewer. An arrow means "gives to".

```mermaid
flowchart TB
    PL["Pluck"] -->|"stat blocks"| TK["Turnkeeper"]
    TK -->|"pawns to print"| PS["Pawn Shop"]
    PL -->|"pictures"| any["Any app that takes a picture"]
```

### Contracts at a glance

| Contract | Written by | Read by | Defined in |
|---|---|---|---|
| [Library list and downloads](#scrollkeepers-shared-folder) | Scrollkeeper | Mapsmith, Pluck, Pawn Shop, Turnkeeper, Field Guide | `ScrollkeeperLibrary`, in the kit |
| [Links to Scrollkeeper](#scrollkeepers-links) | Mapsmith, Pluck, Field Guide | Scrollkeeper | `HandoffRequest`, in Scrollkeeper |
| [Links back](#scrollkeepers-links) | Scrollkeeper | Mapsmith, Pluck, Field Guide | `HandoffStatus`, in Scrollkeeper |
| [Title list file](#the-title-list-file) | Scrollkeeper | Pluck, Field Guide | `TitleIndex`, in Scrollkeeper |
| [Shared library](#the-shared-library) | Pawn Shop, Turnkeeper, Field Guide | The same three | SharedLibraries, in the kit |
| [iCloud](#icloud) | Pawn Shop, Turnkeeper, Field Guide | The same three | TablesideSync, in the kit; two zones in the apps |
| [Pawns to print](#pawns-to-print) | Turnkeeper | Pawn Shop | `PawnSheetRequest`, in the kit; the sheet file in Pawn Shop |
| [Stat blocks](#stat-blocks) | Pluck | Turnkeeper | `StatBlockExport`, in Pluck |
| [Data for Android](#the-android-apps) | Field Guide, Chronicle Keeper | Their Android apps | Each app's packing script |

## The App Group

An App Group is a folder that apps of one developer may share. All apps are in it but Chronicle Keeper. It holds two
folders, and an arrow means "writes".

```mermaid
flowchart TB
    SK["Scrollkeeper"] --> one["Folder: Scrollkeeper"]
    PS["Pawn Shop"] --> two["Folder: Tableside"]
    TK["Turnkeeper"] --> two
    FG["Field Guide"] --> two
```

- On iPad and iPhone the group is `group.io.github.scooper4711.tableside`. On the Mac its name starts with the developer
  team's ID, which the build fills in (`ToolkitGroup`).
- A build without the group, such as one built from source, still works: it keeps its own folder and shares nothing.

## Scrollkeeper's shared folder

Only Scrollkeeper writes here. The others read.

| Item | What it is |
|---|---|
| `library.json` | The list of what the user owns |
| `Files/` | The downloads, a folder for each title; an archive is unpacked as a folder |
| `Covers/` | The cover pictures the list names |
| `.demo-library` | Marks the folder as the demo's (Mac only). A normal launch clears it |

**The list** has these fields, in format 1:

| Field | Meaning |
|---|---|
| `formatVersion`, `generatedAt` | The format and when it was written |
| `downloadFolder` | `isShared`, and the `path` when the user chose another folder |
| `titles[]` | `sku`, `title`, `kind`, `gameSystem`, `series`, `number`, `levels`, `cover`, `downloaded` |
| `titles[].editions[]` | `name`, `kind`, `path`, `isFolder`, `downloaded`, `outdated` |

Its rules:

1. Scrollkeeper writes the file whole, only when its contents change, and never before it has a library. So "no file"
   means "nothing loaded yet", and an empty list means "owns nothing".
2. After each write it posts the Darwin notification `io.github.scooper4711.tableside.library-changed`.
3. A reader looks at `formatVersion` first. A newer one is reported as such, never guessed at.
4. A new field doesn't raise the format. A change that breaks a reader does.
5. On the Mac the user can keep downloads elsewhere. Then `isShared` is false, and another app reaches them only when
   the user picks that folder in it.

| Reader | List | Files | Hears of changes |
|---|---|---|---|
| Mapsmith, Pluck | Yes, through the kit's `ScrollkeeperBridge` | Opens the title's PDFs | Yes |
| Field Guide | Yes, with its own `ScrollkeeperLink` | Reads art and book text | When the user returns to it |
| Pawn Shop, Turnkeeper | Only to find the downloads folder | Look for PDFs with art | No |

## Scrollkeeper's links

An app asks Scrollkeeper for a title by its SKU, Paizo's product number.

| Link | Asks Scrollkeeper to |
|---|---|
| `scrollkeeper://open?sku=<SKU>&app=<app>` | Open the title in that app, downloading it first if needed |
| `scrollkeeper://download?sku=<SKU>&app=<app>` | Download the title |
| `scrollkeeper://index?app=<app>` | Hand over the title list file (Mac) |

`<app>` is `mapsmith`, `pluck` or `fieldguide`. Scrollkeeper answers no other name. When Scrollkeeper isn't installed,
the app offers its download page.

### On the Mac

Scrollkeeper works in the background and reports back. An arrow is a link or an opened file.

```mermaid
sequenceDiagram
    participant App as Mapsmith, Pluck or Field Guide
    participant SK as Scrollkeeper
    participant Paizo
    App->>SK: open, with SKU and app
    SK->>Paizo: download
    SK->>App: handoff, downloading
    Paizo-->>SK: the PDF
    SK->>App: handoff, done
    SK->>App: opens the PDF
```

The report is a link in the app's own scheme: `<app>://handoff?sku=<SKU>&state=<downloading|done|failed>`, with
`fraction` (0 to 1) while downloading and `reason` after a failure. A failure without a `sku` is about the title list.

### On iPad and iPhone

An app there can't work in the background for another one, so nothing is sent back. An arrow is a link, a write or a
read.

```mermaid
sequenceDiagram
    participant App as Mapsmith, Pluck or Field Guide
    participant SK as Scrollkeeper
    participant Folder as Shared folder
    App->>SK: open or download
    Note over SK: comes forward and downloads
    SK->>Folder: PDF and list
    Note over App: the user returns
    App->>Folder: reads the list, opens the PDF
```

There, `index` only brings Scrollkeeper forward.

### The title list file

On the Mac, `index` makes Scrollkeeper write `<app>.scrollkeeperindex` and open it in the app that asked. It is for an
app that can't read the shared list. Format 1 holds `formatVersion`, `generatedAt` and `titles[]` with `sku`, `title`,
`kind`, `series`, `number` and `downloaded`. Pluck asks when the shared list is missing or can't be read, Field Guide
asks beside reading the list, and Mapsmith never asks.

The design behind the links is in Scrollkeeper's
[app hand-off design](https://github.com/scooper4711/scrollkeeper/blob/main/docs/specs/app-handoff/design.md).

## The shared library

Pawn Shop, Turnkeeper and Field Guide keep one library, so a PDF read in one shows its art in all three. An arrow means
"puts in".

```mermaid
flowchart TB
    PS["Pawn Shop"] -->|"art, names, tags, custom pawns"| L[("Tableside/Library.sqlite")]
    TK["Turnkeeper"] -->|"art, custom creatures, pasted pictures"| L
    FG["Field Guide"] -->|"art"| L
```

| Item in `Tableside/` | What it is |
|---|---|
| `Library.sqlite` | The library |
| `Sources/` | PDFs an app keeps a copy of |
| `Pictures/` | The pictures cut from the PDFs |
| `Custom/` | Pictures the user added |

### Who does what with it

| In the library | Pawn Shop | Turnkeeper | Field Guide |
|---|---|---|---|
| Art from PDFs | Reads PDFs, shows pawns | Reads PDFs, shows it with creatures | Reads PDFs, shows it with creatures |
| Names and tags on a pawn | Changes them | | |
| Custom creature with a stat block | Shows it as a pawn, can hide it | Makes, changes and deletes it | Shows it |
| Custom pawn without one | Makes, changes and deletes it | Shows it by name | |
| Picture pasted for a creature | Shows it as a pawn, can hide it | Adds and removes it | Shows it with the creature |

### Rules for all three

1. **Writes are short.** A PDF is read first, and stored in one transaction.
2. **One reader per PDF.** An app claims a PDF before storing it. A claim left by a crash ends after ten minutes.
3. **Changes are announced** with the Darwin notification `io.github.scooper4711.tableside.shared-library-changed`, and
   every app then reads what changed.
4. **The database is closed in the background** on iPad and iPhone, since the system ends an app that holds a lock
   there.
5. **The schema only grows.** The library names the oldest version that may write. An older app then only reads, and
   asks the user to update.
6. **Access is per app.** Each app remembers for itself how it reaches a PDF, because the system grants that to one
   app.
7. **Removing is for everyone.** A PDF or a custom pawn removed in one app is gone from all three. Pawn Shop asks first
   when custom pawns would go.

Details: [shared libraries design](docs/specs/shared-libraries/design.md).

## iCloud

The three apps also share one iCloud container, in the user's private database. No server of ours is involved. Each zone
has one owner in the code, and an arrow means "syncs".

```mermaid
flowchart TB
    kit["All three, through the kit"] --> Library["Zone: Library"]
    kit --> Pictures["Zone: Pictures"]
    TK["Turnkeeper"] --> TZ["Zone: Turnkeeper"]
    PS["Pawn Shop"] --> PZ["Zone: PawnShop"]
```

| Zone | Holds | Owner |
|---|---|---|
| `Library` | What was read from each PDF, names and tags, custom creatures, pasted pictures and which creature each is for | The kit's `LibrarySync` |
| `Pictures` | The pictures cut from PDFs | The kit's `PictureCloud` |
| `Turnkeeper` | Campaigns, parties, scenarios, encounters, sessions and what belongs to them | Turnkeeper's `CampaignSync` |
| `PawnShop` | Pawn Shop's own settings for a pawn: how its picture is placed, and its tags | Pawn Shop's `CustomPawnSync` |

**Never synced:** the PDFs themselves, how an app reaches them, the watched folders and the claims.

### Rules for iCloud

1. An app's own zone runs on the kit's engine, as a `SyncZoneHandler`. There is no second engine for this container.
2. A record in a newer format is kept aside and never overwritten. The app reads it once it is updated.
3. When iCloud reports that the user deleted the container's data in the system's settings, the code deletes nothing on
   the device. It pauses syncing there, for all three apps, until syncing is turned back on, and then uploads
   everything. The button for that is in the iCloud settings of Pawn Shop and Field Guide. Turnkeeper has none yet.
4. Test builds and released builds use separate data (Development and Production).
5. A new record type or field is in the Production data's schema before a released build writes it. Otherwise iCloud
   refuses the save.

### Containers of one app

These aren't shared. They are listed so that nobody looks for them above.

| App | Its own container holds |
|---|---|
| Field Guide | Meant for what it read about creatures in the user's books; iCloud doesn't take it yet ([field-guide#299](https://github.com/scooper4711/field-guide/issues/299)) |
| Pawn Shop | The sheets the user saves in iCloud Drive |
| Chronicle Keeper | The user's Organized Play records |

Details: [library sync design](docs/specs/library-sync/design.md).

## Pawns to print

Turnkeeper sends an encounter's creatures to Pawn Shop. An arrow is a link or a file.

```mermaid
flowchart TB
    TK["Turnkeeper"] -->|"Mac: pawnshop://sheet"| PS["Pawn Shop: a new sheet"]
    TK -->|"iPad: .pawnsheet file, share sheet"| PS
```

- **On the Mac** the link is `pawnshop://sheet?request=<data>`. The data is JSON in URL-safe base64: `formatVersion`,
  `title`, and `lines[]` with `name`, `count` and `pawnID`. The menu item shows only when an app answers the link.
- **On iPad and iPhone** Turnkeeper writes a `.pawnsheet` file (type `io.github.scooper4711.pawnsheet`). Pawn Shop owns
  that format, and the kit writes the part of it that a request needs.
- `pawnID` is the art's ID in the shared library. A pawn that Pawn Shop doesn't find becomes a placeholder with its
  name.
- A newer format than Pawn Shop knows is refused, with the advice to update.

## Stat blocks

Pluck copies a stat block from a PDF, and Turnkeeper makes a custom creature from it, by paste or drag. Pluck puts three
forms side by side:

| Form | For |
|---|---|
| `io.github.scooper4711.pluck.statblock`: JSON with `format` and `blocks` | Turnkeeper |
| HTML | Word processors |
| Plain text | Everything else, and Turnkeeper when it can't use the first |

Pluck owns the format. The kit's `PluckStatBlock` (in Bestiary) reads it and refuses a newer one.

Pictures from Pluck are ordinary ones: PNG and TIFF when copied, WebP and PNG when dragged. That is no contract of ours:
any app can take them.

## The Android apps

The Android apps hand nothing to each other. They get their data from the Apple apps when they are built, not while they
run. An arrow means "is built into".

```mermaid
flowchart TB
    FG["Field Guide"] -->|"catalog, fonts, skins"| FGA["Field Guide for Android"]
    CK["Chronicle Keeper"] -->|"item prices, icons, skins"| CKA["Chronicle Keeper for Android"]
    kit["Tabletop Kit for Android"] --> FGA
    kit --> CKA
    kit --> SKA["Scrollkeeper for Android"]
```

| Contract | Rule |
|---|---|
| Data bundle | For Field Guide and Chronicle Keeper only. Made by the Apple app's store build, with a `manifest.json` that names the versions in it |
| Which bundle | The Android repo names one by tag and checksum, so a new bundle never arrives by itself |
| Check | The Android build reads the bundle with the app's own readers, and stops when it can't |
| Skins | `skins.json`, format 1, defined by the kit's PaintedSkins, written by each app's export tool, read by the Android kit |
| Shared Android code | [Tabletop Kit for Android](https://github.com/scooper4711/tabletop-kit-android), as a Git submodule |

## Shared at build time

Chronicle Keeper shows the same picture for an item as Field Guide. It copies Field Guide's choice of icons into its own
repo, with a script that is run by hand after Field Guide's data changes. The two apps don't talk to each other.

## Changing a contract

1. **Think of the older reader.** It ignores a field it doesn't know. Raise the format's number when it would get
   something wrong. Release the readers first, then the writer.
2. **Think of the older writer: that is where data gets lost.** An app that writes the same file or record whole drops
   the field it doesn't know. A new optional field is enough only where the store keeps it: a column, an iCloud field,
   or a record stored as the app encoded it. Otherwise the number rises with the new field, and the older app only
   reads, or keeps the record aside.
3. **Users update one app at a time.** So every pair of an old and a new version must either work or say which app to
   update.
4. **Change this file in the same piece of work**, and tell the owners of the apps in the table at the top.

## What was read

| Repository | Commit |
|---|---|
| tabletop-kit | `b7086d9` |
| scrollkeeper | `3985da7` |
| mapsmith | `08b90e8` |
| pluck | `20b969a` |
| pawn-shop | `b986992` |
| turnkeeper | `61edc20` |
| field-guide | `5545d12` |
| chronicle-keeper | `5e9dc1e` |
| tabletop-kit-android | `05a3049` |
| field-guide-android | `d44cfd3` |
| scrollkeeper-android | `33fc199` |
| chronicle-keeper-android | `e369387` |
