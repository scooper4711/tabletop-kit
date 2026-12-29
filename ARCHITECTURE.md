# Tabletop Kit: architecture

Read from the code at commit `b7086d9`. How the apps work together, and the formats they share, are in
[COOPERATION.md](COOPERATION.md).

## In short

Tabletop Kit is one Swift package with many small libraries, and each app takes only those it needs. Some read PDFs,
some know the creatures and their rules, some keep a library that three apps share, and some draw. It has no app of its
own and no outside dependencies.

## The groups

The libraries fall into five groups and one library that stands under most of them. An arrow means "imports from".

```mermaid
flowchart TB
    library["Shared library and sync"]
    services["Services for apps"]
    creatures["Creatures and rules"]
    pdf["Reading PDFs and pictures"]
    look["Look"]
    shared["TablesideShared"]
    library --> pdf
    library --> creatures
    creatures --> look
    library --> shared
    services --> shared
    creatures --> shared
    pdf --> shared
    look --> shared
```

| Group | Libraries |
|---|---|
| Reading PDFs and pictures | ArtExtraction, PDFKitSafety, PDFObjects, PageFonts, PictureText |
| Creatures and rules | Bestiary, CreatureImport, CreatureIcons, BattleCards, SourceAttribution |
| Shared library and sync | SharedLibraries, CreatureArt, TablesideSync, TablesideSyncUI |
| Look | ArtPieces, PaintedSkins, AppNotices |
| Services for apps | TablesideAccounts, OrganizedPlay, DocumentCapture |
| Under most of them | TablesideShared |

Libraries for tests and the command-line tools are [at the end of the graphs](#for-tests-and-tools).

## Who imports whom

In every graph of this part, an arrow means "imports". They come from the targets in `Package.swift`
(`swift package dump-package` prints them as JSON), compared with the `import` lines in `Sources`: the two agree.

### Reading PDFs and pictures

Three libraries here stand alone, and only ArtExtraction needs something from outside the group.

```mermaid
flowchart TB
    ArtExtraction --> PDFKitSafety
    ArtExtraction --> TablesideShared
    PageFonts --> PDFObjects
    PictureText
```

### Creatures and rules

Bestiary is the model that the others build on.

```mermaid
flowchart TB
    BattleCards --> Bestiary
    BattleCards --> ArtPieces
    CreatureIcons --> Bestiary
    CreatureIcons --> TablesideShared
    CreatureImport --> Bestiary
    SourceAttribution
```

### Shared library and sync

The store knows nothing of iCloud: TablesideSync sits on top of it.

```mermaid
flowchart TB
    TablesideSyncUI --> TablesideSync
    TablesideSyncUI --> SharedLibraries
    TablesideSync --> SharedLibraries
    CreatureArt --> SharedLibraries
    CreatureArt --> ArtExtraction
    CreatureArt --> Bestiary
    SharedLibraries --> ArtExtraction
    SharedLibraries --> TablesideShared
```

### Look

A skin is a table of faces, drawn with pieces of art that the app holds.

```mermaid
flowchart TB
    PaintedSkins --> ArtPieces
    ArtPieces --> TablesideShared
    AppNotices
```

### Services for apps

OrganizedPlay passes TablesideAccounts on, so an app that imports it has the account types too.

```mermaid
flowchart TB
    OrganizedPlay --> TablesideAccounts
    OrganizedPlay --> TablesideShared
    TablesideAccounts --> TablesideShared
    DocumentCapture --> TablesideShared
```

### For tests and tools

The table shows what no shipping app may import. The tools run on a Mac, when an app is built or its data is imported.

| Target | Imports | Used for |
|---|---|---|
| ArtExtractionTestSupport | ArtExtraction | Drawing small test PDFs laid out like Paizo's |
| PictureTextTestSupport | nothing | Whether text recognition works on this machine |
| TablesideSyncTestSupport | nothing | Comparing records with an iCloud schema file |
| TablesideAccountsTestSupport | TablesideAccounts | A made-up service that counts sign-ins |
| PDFKitSafetyTestSupport | nothing | The kit's own tests only |
| DemoLibrary, DemoLibraryTool | ArtExtraction, ArtExtractionTestSupport, TablesideShared | The PDFs of Scrollkeeper's demo library |
| SkinArtImport | PaintedSkins, ArtPieces | Copying a skin's art into an app |
| CardArtImport | BattleCards | Copying the battle cards' art into an app |
| LicenseTextTool | AppNotices | Turning a Markdown license into plain text |
| SourceAttributionTool | SourceAttribution | The list of books not attributed yet |

## Which app uses which library

"Yes" means that the app itself imports the library. "Import" means that only the app's tool on the Mac does, the one
that prepares its data. Read from each app's `Package.swift` and `import` lines on `main`, at the commits named in
[COOPERATION.md](COOPERATION.md#what-was-read).

| Library | Scroll-keeper | Map-smith | Pluck | Pawn Shop | Turn-keeper | Field Guide | Chronicle Keeper |
|---|---|---|---|---|---|---|---|
| TablesideShared | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| AppNotices | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| TablesideAccounts | Yes | | | | Yes | | Yes |
| OrganizedPlay | | | | | Yes | | Yes |
| DocumentCapture | | | | | Yes | | Yes |
| PictureText | | | | | Yes | | Yes |
| PDFObjects | | | Yes | | | | |
| PageFonts | | | Yes | | | Yes | |
| PDFKitSafety | | | | | | Yes | |
| ArtExtraction | | | | Yes | Yes | Yes | |
| SharedLibraries | | | | Yes | Yes | Yes | |
| TablesideSync | | | | Yes | Yes | Yes | |
| TablesideSyncUI | | | | Yes | | Yes | |
| CreatureArt | | | | | Yes | Yes | |
| Bestiary | | | | Import | Yes | Yes | Import |
| CreatureImport | | | | Import | Import | Import | Import |
| SourceAttribution | | | | Import | Import | Import | Import |
| BattleCards | | | | | Yes | Yes | |
| CreatureIcons | | | | | | Yes | |
| ArtPieces | | | | | Yes | Yes | Yes |
| PaintedSkins | | | | | Yes | Yes | Yes |

So a change to TablesideShared or AppNotices reaches all seven apps, and a change to the shared library reaches three.

## What each library is responsible for

"Runs on" says where its code may be called. "Anywhere" means that it holds no shared state.

### Reading PDFs and pictures

| Library | Responsible for | Not for | Runs on |
|---|---|---|---|
| ArtExtraction | Finding pawns, tokens, cards and items in a PDF the user owns, with their names and pictures | Keeping them: that is SharedLibraries. It still holds `ArtLibrary`, the older store, which apps move in from | Anywhere; reading holds its thread |
| PDFKitSafety | Turning an exception from PDFKit into an error Swift can catch | Any other PDF work | Anywhere |
| PDFObjects | Giving each object inside a PDF its type | Meaning: it doesn't know what a page shows | Anywhere |
| PageFonts | The real fonts of a page's text | The text itself | Anywhere |
| PictureText | Reading the lines of text in a picture, on the device | Understanding them | Anywhere |

### Creatures and rules

| Library | Responsible for | Not for | Runs on |
|---|---|---|---|
| Bestiary | The creature model, its rules (conditions, templates) and how a stat block reads | Drawing, and the user's own creatures' storage | Anywhere |
| CreatureImport | Turning the pf2e system's data into that model | Anything in a shipped app | A tool on the Mac |
| CreatureIcons | The drawing that stands in for a creature without art | Choosing between art and icon: the app does | Anywhere |
| BattleCards | Drawing a creature's card, front and back | Finding its art: the app hands that in | Main actor |
| SourceAttribution | The license notices of the books that game text comes from | Reading the game text | A tool on the Mac |

### Shared library and sync

| Library | Responsible for | Not for | Runs on |
|---|---|---|---|
| SharedLibraries | The database that three apps write: PDFs read, art, names and tags, custom creatures. Also what to send to iCloud and how a record from another device is merged | Talking to iCloud | One thread at a time: an app keeps it in an actor, or on the main actor |
| CreatureArt | The library as Turnkeeper and Field Guide use it: watched folders, matching art to a creature | Pawn Shop's needs: that uses the store directly | An actor with a queue of its own |
| TablesideSync | The iCloud engine, for the library and for zones an app adds | Deciding who wins a conflict in the library: the store does | Actors: `LibrarySync`, `SyncEngine`, `PictureCloud` |
| TablesideSyncUI | The iCloud section of an app's settings | Starting the sync | Main actor |

### Look

| Library | Responsible for | Not for | Runs on |
|---|---|---|---|
| ArtPieces | Copying and recoloring pieces of the user's art packs | Knowing which screen they are for | Anywhere |
| PaintedSkins | The skins as tables, and drawing them behind an app's screens | An app's own places and faces: it adds those | Main actor for drawing; the tables anywhere |
| AppNotices | The About screen, with the notices Paizo requires | The app's own credits: it hands those in | Main actor |

### Services for apps

| Library | Responsible for | Not for | Runs on |
|---|---|---|---|
| TablesideShared | Reaching Scrollkeeper and the shared folder, opening another app, printing at actual size, settings storage | See [Where it should go](#where-it-should-go) | Main actor for the bridge, printing and views; the rest anywhere |
| TablesideAccounts | The sign-in form, keeping a password in the Keychain, and not sending a refused one again | The sign-in itself: the app talks to the service | Main actor for the form; `KeptPassword` is an actor |
| OrganizedPlay | Finding published adventures on Warhorn; the pace of an app's calls to paizo.com | Reading a player's record | Anywhere |
| DocumentCapture | Bringing in a paper document by scan, photo or file | Reading what it says | Main actor |

## How data moves

### A PDF becomes art in the library

This is `CreatureArtStore` reading a PDF for Turnkeeper or Field Guide. An arrow is a call; a dashed one is what comes
back.

```mermaid
sequenceDiagram
    participant App
    participant Art as CreatureArtStore
    participant Reader as ArtExtraction
    participant Store as SharedLibrary
    App->>Art: addNewFiles
    Art->>Reader: prepare the PDF
    Reader-->>Art: pawns, names, places
    Art->>Store: commit
    Store->>Store: claim, then one transaction
    Store->>Store: draw and save the pictures
    Store-->>Art: report
    Art-->>App: summary
```

Reading happens before the transaction, so the database is locked only for a moment. The claim keeps two apps from
storing the same PDF at once. Details: [shared libraries design](docs/specs/shared-libraries/design.md).

### A change goes to iCloud

This is one change to the library, in any of the three apps. An arrow is a call or a notice.

```mermaid
sequenceDiagram
    participant Store as SharedLibrary
    participant Sync as LibrarySync
    participant Engine as SyncEngine
    participant Cloud as iCloud
    Store->>Sync: library changed
    Sync->>Sync: wait until changes stop
    Sync->>Engine: something to send
    Engine->>Store: which records, through LibrarySync
    Engine->>Cloud: records
    Cloud-->>Engine: saved, or a newer record
    Engine->>Store: note it or merge it, through LibrarySync
```

Details: [library sync design](docs/specs/library-sync/design.md).

## Rules that hold it together

1. **No outside dependencies.** The store uses the system's SQLite.
2. **SharedLibraries never imports CloudKit.** An app that doesn't sync shouldn't need it.
3. **The store never imports Bestiary.** A custom creature is stored as the app encoded it, with its name, game and size
   beside it. That's how Pawn Shop shows creatures without knowing a stat block.
4. **Nothing in the kit imports an app**, and no library knows which screen it is on.
5. **A shipping app never imports a library for tests.**
6. **Stored formats only grow, and an older app must not lose what a newer one wrote.** A new optional field is enough
   where the store keeps what an older app doesn't know: a column, an iCloud field, or a record stored as the app
   encoded it. Where an older app writes the whole thing again, the format's number rises too. See [Changing a
   contract](COOPERATION.md#changing-a-contract).
7. **Apps ask for the kit `from:` a version**, so a new public name can clash with an app's own at its next update.

## What is stored where

| Thing | Where | Owned by | Who else reads it |
|---|---|---|---|
| The shared library | `Library.sqlite` in the App Group, with `Sources`, `Pictures` and `Custom` beside it | SharedLibraries | Pawn Shop, Turnkeeper, Field Guide, and older versions of each |
| The library in iCloud | Zones `Library` and `Pictures` | TablesideSync | The same apps on other devices |
| What a device knows of iCloud | Tables in `Library.sqlite` | SharedLibraries | The other two apps on the device |
| Uploads under way | `Sync/Outgoing/<app>` beside the database | TablesideSync | Nobody |
| Scrollkeeper's list | `library.json` in the App Group | The format: TablesideShared. The file: Scrollkeeper | Mapsmith, Pluck, Pawn Shop, Turnkeeper, Field Guide |
| The older art library | `art-library.json` in an app's own folder | ArtExtraction | Read once, when an app moves into the shared library |
| A kept password | The Keychain, under a name the app gives | TablesideAccounts | The same app on other devices, when it chose iCloud Keychain |
| That a password was refused | The app's settings, under a key the app gives | TablesideAccounts | Nobody |
| Painted or Flat | The app's settings, under a key the app gives | PaintedSkins | Nobody |
| The last page setup | The app's settings | TablesideShared | Nobody |
| The skins as data | `skins.json`, written by each app's export tool at build time | The format: PaintedSkins. The file: the app | The Android apps |

The formats that cross from one app to another are described in [COOPERATION.md](COOPERATION.md).

## Where it should go

This part is a proposal. The groups above are in good order: no arrow runs in a circle, and most libraries do one thing.
Two don't.

**TablesideShared has no line for what it isn't for.** That is the sign that it does several unrelated things. It could
become three libraries. An arrow means "imports".

```mermaid
flowchart TB
    handoff["Hand-offs between apps"]
    printing["Printing at actual size"]
    basics["Basics: group, settings, names"]
    handoff --> basics
    printing --> basics
```

| Part | What moves there | Who would import it |
|---|---|---|
| Hand-offs between apps | The contracts: the words of the links, the library list, the title list, the pawn sheet request. Also the bridge to Scrollkeeper and opening another app | Scrollkeeper, Mapsmith, Pluck, Pawn Shop, Turnkeeper, Field Guide |
| Printing at actual size | The printer, the page setup, paper sizes | The apps that print to scale |
| Basics | The App Group, settings storage, folder names, the User-Agent, scaled pictures | All |

The first part is what makes the split worth its cost. Today Scrollkeeper and the apps that call it each spell out the
words of the links. With one definition that both sides import, they can't drift apart. TablesideShared would stay as a
name that passes the three on, as OrganizedPlay does with TablesideAccounts, so no app has to change an import.

**ArtExtraction still holds the store that SharedLibraries replaced.** `ArtLibrary` is needed to move in from an old
library, and SharedLibraries takes its data types from it. A user may open an old library long after everyone else has
moved, so the store can't go by itself. It can go once it is decided which app versions may still move in; the types
stay.
