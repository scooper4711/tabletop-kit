# Tabletop Kit: design

A Swift package (`Package.swift`, macOS 15 and iOS 18) of libraries the apps depend on by URL and version tag.
Each library is unit tested on test PDFs drawn by `ArtExtractionTestSupport`; CI also builds for the iOS
simulator.

## Modules
| Module | Contents |
|---|---|
| `ArtExtraction` | PDF scanning, pawns, tokens, Battle Cards, figures, fingerprints, and the art library |
| `ArtExtractionTestSupport` | Test PDF drawing (`DrawnPawn`, `DrawnToken`, `DrawnCard`, `makePDF`, …), published for the apps' tests |
| `PDFKitSafety` | PDFKit calls that can raise an Objective-C exception, read once more and then made to throw a Swift error instead (Objective-C, #232, #271) |
| `PDFObjects` | Typed wrappers for Core Graphics' PDF objects and operator operands, shared by `PageFonts` and Pluck |
| `PageFonts` | The fonts of a page's text, and the shapes around it, read from the page's drawing commands, from Pluck |
| `PictureText` | The lines of text in a picture, by the system's text recognition (`docs/specs/picture-text`) |
| `PictureTextTestSupport` | Whether text recognition works on the machine a test runs on |
| `CreatureArt` | `CreatureArtStore`, an actor over `ArtLibrary` that Turnkeeper and Field Guide share |
| `Bestiary` | Creatures, stat-block presentation, conditions and rules text, from Turnkeeper |
| `CreatureImport` | The pf2e repository's creatures, conditions and glossary, written for `Bestiary` to load |
| `BattleCards` | SwiftUI card fronts and backs, card text, glossary popovers, fonts, and `CardArtImport` |
| `ArtPieces` | Copying, patching, shading and tinting pieces of the Rexard packs, without SwiftUI |
| `PaintedSkins` | The apps' painted skins, and `SkinArtImport` |
| `AppNotices` | The About screen with Paizo's required notices |

## Fonts of a page's text
PDFKit names a font only when it is installed; any other reads as Helvetica without bold, and a line whose font
changes comes as one run. `PageFontReader` takes the names from the page's drawing commands, so they are the same on
every device. An app asks for each character, by the box PDFKit gives it, and cuts its runs where the answer changes.
- It decides nothing by the device's fonts: a font without widths of its own is measured by a fixed table
  (Helvetica, Times), else by a default width.
- Sideways and slanted text isn't found, so an app falls back on PDFKit's font there.
- A page stored turned (`/Rotate`) is read upright, spans and shapes alike, if more of its text is level after
  the turn than before. Some sheets have a `/Rotate` but level text in their own coordinates; those stay as
  they are, as do pages without text. `upright` is the turn the reader chose, so an app never looks at `/Rotate` itself. PDFKit's boxes stay in the page's own
  coordinates: `font(at:)` turns them itself, and an app turns its other rectangles with `upright`.
- It ignores text rise (`Ts`) and fonts set through a graphics state (`gs`): in 15 Paizo rulebooks the rise is always
  zero and no font is set that way.
- It stands apart from `ArtExtraction`'s `PageScanner`, which reads pawns' names. Those feed the prints' keys, so a
  change there could read every library again.

## Paizo pawn PDFs
Measured across 61 Pathfinder and Starfinder pawn PDFs:
- Most pawns have a cut outline: a stroked path of straight edges and two curves (`v`/`c`) that round the
  head corners. Outlines are drawn on the page or inside a form XObject; the stroke is red, but detection
  relies on shape and size, not color.
- Upright outline sizes (points): small 60×81, medium 81×138, large 138×180, huge 215×281. Mediums stand
  upright on the page; small, large and huge are printed sideways, with the curves on the left or right edge.
- Pages come in pairs: a front page followed by its back. The back page mirrors positions around the page's
  vertical axis (offset by any bleed) and flips the art horizontally. Cover and credit pages have no outlines.
- Art is clipped to a frame cell around each outline, so a clip to the outline never picks up a neighbor.
- The label sits inside the outline's foot: the name in the largest type (one or two lines), the copyright
  in fine print, and in some products a reference code (such as "B 62") in fine print in a corner. Some
  labels are drawn twice (fill and outline), so their text reads each chunk twice.
- A page holds several copies of a pawn that differ only in a colored badge. Newer PDFs reuse one image
  object for the copies; older ones embed each copy again with different compression. One name can also
  have different art.
- Token PDFs print round tokens instead. Each token's art is images clipped to a circle (a `W n` path of
  curves, sometimes cut flat on one side), reaching a 1/8" bleed past the cut. Measured on two:
  - Alien Core Token Box: art pages alternate with label pages, which mirror the art pages' positions and
    print each token's number, name and copyright on a dark disc. The red cut circles are one raster overlay
    across the page; colored bands at the foot tell copies apart. Clips are 90, 162 and 232 pt (1", 2", 3"
    cuts); art reaching past the circle is embedded as separately cropped images per copy.
  - Murder in Metal City Tokens: 62 pt clips on a full-page dark background image, the art transparent
    around the figure (a soft mask), the cut line a filled vector ring, and the name set along the rim one
    letter per text object, twice (outline and fill), with copy numbers ("Smog Scamp 2"). The second page is
    the duplex back. The font maps a hyphen through its ToUnicode CMap only.
- Some products print pawns without cut outlines: the second half of Monster Core Pawn Box (large pawns, sideways,
  three by five to a page) and all of Dawn of Flame (mediums upright, smaller and larger ones sideways). Each pawn
  is a picture with a soft mask, about 10 pt of bleed larger than its outline (a medium's is about 100 × 146 pt),
  with the name and copyright printed along its foot, inside the picture's edge or just outside it. A picture
  counts as a pawn by its transparency, its size (from 36 pt to a gargantuan outline's 360 pt, which keeps
  covers' art out) and a label beside it; a copyright line is not needed, and is left out of the name. Labels are
  drawn twice (a fill and an outline), the copies sometimes split into different pieces, and words are broken
  where the type is kerned ("PITB", "ORN ADEPT"). Back pages draw the same image objects mirrored.
- Not yet handled: pages that are only a raster image (the second half of NPC Core), and terrain sets with
  rectangular outlines.

## Paizo Battle Cards
Measured across eleven decks (Bestiary 1–3, Monster Core, NPC, NPC Core, Abomination Vaults, Book of the Dead,
Fists of the Ruby Phoenix, Alien Archive 1 & 2 and 3 & 4), 289 × 425 pt cards (Starfinder 289 × 431):
- Layouts: one PDF with each card's art page just before its stat page (Bestiary); one PDF with runs of stat
  pages each followed by a run of the same cards' art (Monster Core, NPC Core: runs of about 110); or two PDFs,
  "… FRONT(S)" and "… BACKS", paired page by page. Art pages print no text, except Starfinder's, which print the
  name above the art. The NPC deck's combined PDF prints no art of its own, and the Deck of Endless NPCs is not
  a Battle Cards deck.
- An art page draws the background, frame and badges every card shares, then the card's own pictures. The
  creature is the last of those, an image with a soft mask that is transparent around the figure; first-edition
  decks draw a zoomed copy of it behind the frame, and the creature's canvas is often the whole card, with
  transparent margins.
- The creature's picture is the pawn box's painting, at about 2.9 times the pixels across (1.2 to 6.3) in the
  Bestiary deck, and some cards use different paintings from the pawn box (Giant Centipede, Flash Beetle, Orc
  Warrior).
- PDFKit reads stat pages in a mostly natural order: "AEON, ARBITER CREATURE 1" (a backspace sometimes follows
  the name), then the traits in capitals, wrapping onto the Perception line in Bestiary 2. On a few cards the
  alignment and size come before or after the name. Starfinder prints "NAME CR n", "XP n" and "LE Medium
  humanoid (human)", but sometimes the name shares its line with the type, or CR comes several lines down.
  Long stat blocks continue on a card headed "(Name; continued from card n)".
- Reading all eleven decks takes about 35 seconds (release build); they give about 2,700 creatures.

## Extraction (`ArtExtraction/Extraction`)
- `PageScanner` walks a page's content stream with `CGPDFScanner`, tracking `q`/`Q`/`cm`, recursing into
  form XObjects (with their `Matrix`), and building paths from `m l c v y re h`.
  - On `S`/`s`/`B`/`b` it records each subpath with two curves and otherwise straight edges as an `Outline`:
    its bounding rect in page space and the edge holding the curves (`headEdge`).
  - On `Do` of an image it records an `ImagePlacement`: the rect, transform and stream, the circle it is
    clipped to (a `W` path of one subpath with at least three curves whose points all lie on a fitted circle,
    kept through `q`/`Q`), and the image's `ImageIdentity` (SHA-256 of its data and a 16×24 grayscale
    thumbnail of its decoded pixels), computed once per image object.
  - It records each piece of text shown (`Tj`, `TJ`, `'`, `"`) where its text matrix (`BT`, `Tm`, `Td`,
    `TD`) puts it, decoded through the font's ToUnicode CMap (`FontDecoder`: `bfchar` and `bfrange`).
- `TokenFinder` turns a page's clip circles 36–306 pt across, outside pawn outlines and with art images, into
  `FoundToken`s with their images, fingerprint and the text inside. `TokenPairing` pairs token pages like
  outline pages (most common mirror axis over same-row, same-size circles): a mirrored token is the back when
  it shows the same art, or when it carries words and the front has none (a label side). Names come from the
  token's text in lines (letters shown one by one join into a line), dropping lines without letters (token
  numbers), the copyright and repeated lines. The size is the clip less the bleed: under 1.5" medium, 2.5"
  large, 3.5" huge, else gargantuan. `TokenPicture` draws the token's own images alone, with their soft masks,
  clipped to the circle, into a PNG at the sharpest image's resolution (at most 600 dpi): the background, cut
  line, bands and printed names are left out. Same-name copies whose crops differ too much to match stay
  separate pawns (four in the Alien Core box).
- `PawnSize.classify(_:)` matches an outline's upright size to the table within ±4 pt.
- `PawnExtractor`:
  - pairs page *n* with *n+1* when at least half of *n*'s outlines have a same-size outline at the mirrored
    position on *n+1*; the mirror axis is the most common sum of centers of same-row, same-size outlines;
    paired back pages are not read as fronts;
  - gives each front outline its mirrored back (or none, in which case the back is the front mirrored);
  - names each pawn from the text inside the outline (`PDFKitLabelReader` reads runs with their font size):
    only text at least 80% of the largest size, copyright removed, a line break read as a
    space (as nothing after a word's hyphen), doubled chunks read once, title case;
  - sets the rotation (0/90/180/270) that turns the head edge to the top;
  - fingerprints the art (`ArtFingerprint`): the digests of the images inside the outline (at least 20 pt
    across) plus the largest one's thumbnail. Pawns merge only when name and size are equal and the art
    matches: equal digests, or thumbnails with a correlation distance (100 × (1 − r)) of at most 20. Copies
    embedded separately measure up to about 10; different figures start above 40.

## Pawns without outlines (`ArtExtraction/Extraction/FigurePawns.swift`)
- `PawnExtractor.foundArt` reads pages with no sized outlines and no tokens for `FigurePawns`: each image with a
  soft mask at least 36 pt across and no longer than a gargantuan outline. Each piece of text belongs to the picture
  it is printed inside (nearest that picture's edge) or else the nearest picture within 18 pt, judged at about the
  middle of the piece (its start moved half its estimated length along it). A picture with text is a pawn, with or
  without a copyright line; its foot is the edge nearest the middle of its text, and its head the edge across from it.
- Only a page of pawns is read (`FigurePawns.isPawnPage`): one with no type over 12 pt (a title) where at least 0.6
  of the text, by characters, is within 18 pt of a pawn-size picture, masked or not (pages of scenery print some
  pieces without transparency). Covers and ads show pawn-size pictures among titles, blurbs and lists of the
  product's pawns, which would be read as names; Traps & Treasures' cover shows small copies of its pawns with
  their labels. Measured on 84 PDFs: pages of pawns have no type over 8 pt and a share of 0.72 and up; every cover
  and ad with pictures has a title of 29 pt or more.
- `FontDecoder` reads a simple font's codes as single bytes whatever its ToUnicode map says: the maps of Paizo's
  pawn PDFs up to 2017 list one-byte codes in a two-byte code space, beside a two-byte code for the space, and read
  two bytes at a time their labels came out as control characters.
- `PageScanner` records each piece of text's size (`Tf` times the text matrix's vertical scale) and direction.
  `LabelLines` rebuilds the label: pieces are grouped into lines across the text's direction and ordered along it,
  joined without spaces (the text carries its own), skipping a piece that starts within the previous piece's
  estimated length (0.45 em a character) or where it started: the second copy. The lines then go through
  `PawnLabel.name` as outlined pawns' labels do. Names over 60 characters are blurbs, not pawns.
- The size is the one whose upright outline is closest to the picture's upright size (summed differences of width
  and height, small to huge), an estimate, since the bleed varies. The next page is the back when it draws at least
  half of the page's pictures again (same image digests); it is not read as fronts.
- Each pawn is an `ExtractedPawn` with the `.card(imageIndex:)` shape, drawn alone like a Battle Card's creature:
  the face is the picture's opaque bounds on its page, with the rotation that turns the head to the top, and the
  back is the front mirrored. `Figure.draw(in:mirrored:rotation:context:)` turns a figure upright with the same
  transform as `PawnFace`.
- A page after the first that is one image covering 90% of it, with no text or outlines, is listed in
  `ExtractionResult.unreadablePages`.
- `PawnExtractor.version` is 2, so PDFs in which version 1 found nothing are read again; 5 rereads PDFs whose
  covers' and ads' pictures were read as pawns, which takes those out, and 6 those whose labels' fonts were misread.
- Measured: Monster Core Pawn Box gives 411 pawns (202 before, 209 of them from pictures), Dawn of Flame 134
  (none before); NPC Core reports its 16 flattened pages.

## Battle Cards and item decks (`ArtExtraction/Cards`)
- `CardDeck.containing(_:)` takes a PDF whose name, or one of its two enclosing folders, says "Battle Cards"
  (`kind` `.creatures`), or names a deck (the word "deck") that isn't one without art: spell, condition, NPC,
  hero point, harrow, chase, critical, rules, reference, character, many worlds, starship (`.items`).
  A file naming a side (FRONT, FRONTS, BACK, BACKS) is paired with the file beside it whose name differs only
  in naming the other side, or else the only file beside it naming the other side (Relics: "Relic Deck
  Fronts", "Relics Deck Backs"); the BACKS file is the deck's `artFile`, which the library keeps. The title comes
  from the nearest enclosing folder naming the deck and starting with Pathfinder or Starfinder (as Scrollkeeper
  files them), without "(Download)" and "- PDF(s)", or else from the file name.
- `CardPairing` pairs pages: page *n* of both PDFs; or in one PDF, each art page with the page after it when
  such pairs cover over a third of the pages; else, when under a tenth of the pages are art pages (Deck of
  Endless Treasure, whose art and name share a page), each page with itself; else the *k*th page of each run
  of other pages with the *k*th of the run of art pages after it. An art page prints under 80 characters and
  no stat block or item name: the NPC deck's combined PDF credits the illustrator on each art page.
- `CardExtractor` scans art pages with `PageScanner.images(on:)` (placements without identities, which are
  slow to compute) and digests each image once. Images on at least half the art pages, and on three or more,
  are shared; the creature is the last image drawn that is not shared, has a soft mask and is at least 20 pt
  across. It becomes an `ExtractedPawn` with the `.card(imageIndex:)` shape, a face on the art page whose rect
  is the creature's opaque bounds, the back the front mirrored, and the creature's digest and thumbnail as its
  fingerprint.
- `CardStats.read(_:)` reads the stat page's PDFKit text (control characters become spaces). The name is the
  run of words in capitals starting the header's line, or one of the three lines above it; rarity, alignment
  and size words read beside it move to the traits, except after a comma ("Herd Animal, Huge"). Pathfinder's
  traits are the words in capitals between the header and "Perception"; Starfinder's are the size, type and
  subtypes of the first "[alignment] Size type (subtypes)" line, without a book reference after a semicolon.
- `ItemCardText.name(in:)` reads an item card: the words in capitals before "ITEM n" or "MINOR/MAJOR/GRAND
  GIFT" (as `CardStats` reads a creature's), else up to three first lines all in capitals (Deck of Endless
  Treasure) or all in title case: at most five words, each capitalized with a lowercase letter or a joining
  word, no sentence punctuation (the Guns and Gears decks). Names with "instructions", "deck" or "product
  identity" are skipped. An item becomes an `ExtractedPawn` of medium size with no traits and the
  `.item(imageIndex:)` shape, printed as `ArtKind.item`; `ArtEntry.isItem` and `LibraryArt.isItem` mark it, and
  `ArtMerger` merges items only with items. `PawnExtractor.version` 3 rereads PDFs read before item decks; 4 adds decks sold as pictures.
- An item card's name is looked for in `PDFPage.string`, then in the page's lines from the top down
  (`CardExtractor.linesFromTheTop`: `selectionsByLine` sorted by their bounds, pictures' placeholders left out).
  Since macOS 27 PDFKit gives the text of Paizo's cards in the order it was set: the Guns deck's names come last,
  after the copyright and the text, and a placeholder precedes Deck of Endless Treasure's. Read from the string
  alone, seven item decks gave 297 names where they had given 475; with the lines they give those 475 again, and
  three of Deck of Endless Treasure's own cards ("Start Here!" and its two tables of levels).
- `ImageDeck.containing(_:)` takes a folder (or a JPG in one) whose name, or its parent's, names an item deck
  and that holds three or more `…Backs<n>.jpg`, each paired with `…Fronts<n>.jpg`. `ImageDeckExtractor` draws
  the backs at most 520 px on the long side, takes each pixel's median over all backs as the background, and
  makes each pixel transparent below a color difference of 30 (largest channel), opaque from 60, and partly
  transparent between; the picture is cropped to the rows and columns holding at least three opaque pixels.
  `CardNameReader` reads the front's top fifth with Vision's accurate text recognition, keeps the lines at
  least 0.6 as tall as the tallest and at least 30% capitals, and joins them top to bottom. On Weapons &
  Armor this names 100 of 102 cards ("Composite Shortbow" comes out "Shortbow", "Glaive" as "Glawe"). The
  item is an `ExtractedPawn` with the `.drawnItem(png)` shape, kept as a `tokenFile` with `ArtKind.item`. The
  library keeps the folder as the source: its digest hashes its files' names and sizes and its byte count is
  their total, so the folder is known again. `ProductScanner` lists each such folder once.
  Text recognition finds nothing on GitHub's macOS 27 virtual machines (`xcode-27` image, 2026-12-09: "IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver"), where the apps' `appstore.yml` runs its tests. So a test that reads a name off a picture gates on `textRecognitionWorks` from `ArtExtractionTestSupport`, a probe that recognizes a word it has just drawn: `.enabled(if: textRecognitionWorks, "…")`. It runs wherever recognition works and is skipped, with its reason, where it can't. Tests that read pictures go in one `.serialized` suite: Vision's `perform` is synchronous and holds a thread of Swift's concurrency pool for the whole call (about 20 seconds a picture without a GPU), and a three-core hosted runner has three. Three reads at once stalled every other test until the job's limit (pawn-shop#123 on `macos-26`, 2026-12-09); serialized, the same job took 2.5 minutes. The kit's `ImageDeckTests` and `ImageDeckKeyTests` are serialized for that reason. Whether `CardNameReader` should leave the pool for its Vision call is tabletop-kit#168.
- `Figure` (in Extraction) is one image as its page draws it: the image with its soft mask, and its opaque
  bounds in page space, found in a bitmap at most 512 px across (alpha above 24). `pixelArea` is those bounds in
  the image's own pixels. `palette()` counts the opaque pixels of the figure drawn 64 × 64 into 64 colors (four
  levels of red, green and blue); `paletteDistance` is 1 minus the Bhattacharyya coefficient. In the Bestiary,
  the same painting however cropped measured at most 0.013 and different paintings of the same creature 0.027
  or more, so 0.02 is the same painting. Thumbnails (16 × 24) cannot tell these apart, since a crop moves the
  figure in its frame, and Vision's feature prints rate young and adult dragons closer than one painting's crops.

## Changes from Pawn Shop
The extraction and Battle Cards code moved from Pawn Shop (`PawnShopCore/Extraction` and `Cards`) unchanged in
behavior, with these changes for sharing:
- `PDFKitLabelReader` reads label font sizes through Core Text (`CTFontGetSize`) instead of AppKit's `NSFont`, so
  the module builds for iPadOS, where PDFKit's font attributes are `UIFont`s; both are `CTFont`s.
- `Figure`, `ImagePlacement`, `PageScanner.images(on:)` and `EmbeddedImage.maskedImage(of:)` are public, so that
  Pawn Shop's library can find a pawn's figure in a kept PDF and compare paintings (`palette`, `paletteDistance`,
  `isSamePainting`); they move behind the art library (R2) when it comes.
- `ProductTitle.fromFileName(_:)` turns a download's file name into a product title; Pawn Shop's `PawnSource` and
  `CardDeck.title` use it.

## Art library (`ArtExtraction/Library`)
A smaller store than Pawn Shop's `PawnLibrary`, which keeps its own for printing, custom pawns and tagging; both
build on the same extraction.
- Stored in the app's folder: `art-library.json` (`StoredArtLibrary`: sources, entries and watched folders, with a
  version number), kept PDFs in `Sources/<sha256>.pdf`, tokens' art in `Tokens/<uuid>.png`. 74 PDFs (every pawn,
  token and Battle Cards PDF Scrollkeeper holds) give 9,434 entries in an 11 MB file.
- `ArtSource`: SHA-256 id, title, `GameSystem` (from the title), `SourceLocation` (`.kept`; `.referenced` by a
  `FileReference`; or `.inFolder`, a watched folder's reference and the path inside it, since on the iPad access to
  a file found in a chosen folder comes from the folder), byte count, reader version and the count of art found.
- `FileReference` holds a bookmark: security-scoped on the iPad and in sandboxed Mac apps, plain otherwise (the
  scoped one can't be made outside the sandbox). `withAccess` resolves it, starts access, and checks the file
  can be read. `status(of:)` is `.missing` when the file can't be reached, checked once per source until
  `refreshStatuses()`; a file that returns is available again.
- `ArtEntry`: id, name, game, size, traits, fingerprint, `prints` and a `palette` measured when needed. Each
  `ArtPrint` is where one product prints it: source, `ArtKind` (`.figure` for a card's creature or an outline-less
  pawn, `.pawn`, `.token`), face, image index (figures) or token picture file, and copies. Figures come first, the
  sharpest pictures, then the order products were added.
- `prepare(_:)` hashes and extracts off the main thread; `commit(_:location:)` adds the source and merges with
  `ArtMerger`: unnamed art is counted and left out; art with the same name (ignoring case and accents) and game is
  the same painting when the fingerprints match, or, when either is a figure, when the figures' palettes are within
  `Figure.samePaintingDistance`. A pawn's print sets the size. A source read by an older reader is removed and read
  afresh (the library holds no edits of the user's to keep).
- `watch(_:)` remembers a folder and points every source last seen inside it at the new reference (`.inFolder`), since
  sandboxed apps can't use bookmarks made before they were sandboxed; `addNewFiles(progress:)` adds, by `.inFolder` reference, the PDFs
  `ProductScanner.artPDFs(in:)` finds there (names mentioning pawns or tokens, and each Battle Cards deck once as its
  art PDF) that `contains(_:)` doesn't recognize by place and size or contents. 74 PDFs take about two minutes on a
  Mac (release build).
- `picture(of:maxPixels:)` draws the first print that can be drawn: a token's kept picture, or the figure read from
  the PDF (a figure's picture by its index, or the largest picture inside a pawn's outline) turned upright with
  `Figure.draw(in:rotation:)` on a transparent bitmap. Which image that is, `Figure.printed(in:imageIndex:among:)` alone
  decides, also for Pawn Shop's reader, which has a face and an index but no print of the library.

## Creature art store (`CreatureArt`)
Moved from Turnkeeper. `CreatureArtStore` owns an `ArtLibrary` in the folder the app gives it.
`importFolder(_:progress:)` watches a folder and adds its new PDFs by reference; `addNewFiles` does so for the
watched folders (at launch); `addFiles(_:progress:)` keeps copies of chosen PDFs; each returns an
`ArtImportSummary` with a message. `catalog()` refreshes the PDFs' statuses and returns `LibraryArt` for each entry
(remastered when a printing product's title names one of `remasteredProducts`: Monster Core, NPC Core, Alien Core,
Howl of the Wild, Rage of Elements) and an `ArtSourceSummary` for each PDF. `picture(id:maxPixels:)` draws and
caches.

## Creatures (`Bestiary`)
Moved from Turnkeeper's `TurnkeeperKit`: `Creature` and its parts, `BestiaryStore` (the index, packs loaded a pack
at a time, conditions, the glossary and `art-overrides.json`), `StatBlockPresenter` (templates and conditions
applied), the rules the cards need (`CreatureTemplate`, `AppliedCondition`, `ConditionEffects`, `Modifiers`), rules
text, `PlayerDetails` (a linked PC's sheet shown as a creature), Pluck stat blocks and `LibraryArtMatcher` (art
from the art library matched to creatures by name, and with `art(forItemNamed:game:)` to items: by name, then
without grade words, potency runes and numbers; see Turnkeeper's spec). Encounter budgets, challenge points and
everything about campaigns and fights stay in Turnkeeper.

- `TraitImmunities` maps trait slugs to the immunities their rules text grants (construct, mindless, swarm).
  `merged(_:traits:)` appends the missing ones, compared without regard to case, hyphens or spaces, after the
  source's own; `Creature.allImmunities` applies it. Field Guide's import, which works on the raw slugs, calls
  `merged` too. Undead are left alone: their trait grants nothing, and most undead list their immunities.
- `HealthEstimate(hitPoints:maxHitPoints:)` picks a band from the fraction of maximum HP: 1 or more is
  Unharmed, over 0.75 Healthy, over 0.5 Injured, over 0.25 Bloodied, over 0 Near Death, else Down. A creature
  without a maximum is Unharmed unless at 0 HP or less. The app decides when a dying creature counts as Down.

`CreatureFamily` says what sort of creature one is, by its traits: the first of an ordered list wins. Inside three of
these families a narrower one goes first, such as the troll among humanoids; `broader` leads back. It is for the icon
that stands in for missing art (scooper4711/turnkeeper#153). Field Guide's catalog stores its names, so they never
change once released; new ones may be added. It stores them from narrow to broad, and `init(firstKnownOf:)` takes the
first one an app knows, so an older app shows the humanoid for a family it hasn't heard of.

`CreatureIcons` draws them: `CreatureIcon.image(for:)` is a template image for a family, and the beast's paw for a
creature without one. It is a product of its own, so an importer that needs only the family links no SwiftUI. The
drawings are checked in as SVGs (`Artwork/CreatureIcons`, with their credits) and shipped as PNGs in the module's
resource bundle, 64 points high at 1x to 3x (`Artwork/CreatureIcons/render.swift`). They are free drawings for every
family rather than SF Symbols, which may not be used outside Apple's systems: Field Guide for Android can have the same.
An app that didn't ship the bundle gets no image, and an assertion fails in its debug builds.

## Importing creatures (`CreatureImport`)
1. **Pack discovery.** Read `system.pf2e.json` and `system.sf2e.json` for the Actor packs. Scan
   `packs/<system>/<pack>/**/*.json`, keeping `type == "npc"` and complex `hazard` documents.
2. **Normalization.** Each document becomes a `Creature` with the key `<game>.<pack>.<_id>`. Strikes
   come from `melee` items, abilities from `action` items, spells are grouped by `spellcastingEntry`,
   and lore comes from `lore` items.
3. **Rules text.** HTML and Foundry enrichers become `RulesText` runs. `@Check` and `@Damage` stay
   structured so templates and conditions can adjust them. `@UUID` becomes its label, `@Localize` is
   resolved from the lang JSON, and `@Template` becomes prose.
   Formulas (R4.4) go through `RollFormula`: a small parser for Foundry's formula language (numbers, `+ - * /`,
   parentheses, dice, `floor`, `ceil`, `round`, `max`, `min`, `abs`, `ternary`, `gte`, `gt`, `lte`, `lt`, `eq`
   and `@` references) that puts in the values it is given (`FormulaValues`, passed to
   `RulesTextConverter.convert(_:values:)`), works out every part without dice or unknown references, and
   prints the rest (`(floor(2/2))d6` is `1d6`). A formula left with `@actor.level` alone is described by
   `LevelWording`, which works it out for every level from the entry's own (`@item.level`) to 20th; other references are named by
   `FormulaValues.words`. `FormulaWording` is the public entry point, for importers with their own enricher
   code (Field Guide's): the formula worked out, or its description, with room for a damage type. The glossary passes a spell's rank, or an item's level, as both `@item.level` and
   `@item.rank`.
   A `@UUID` to an Item in a compendium pack becomes a `{{link:<id>|<label>}}` run instead, where the glossary
   ID is `<system>.<pack>.<_id>` (links by name are resolved to the `_id`). Links into effect packs stay labels.
4. **Conditions.** The condition packs go to `conditions.json`. sf2e gets the pf2e conditions plus its
   own.
5. **Art overrides.** `art-overrides.json` (creature name → the name its art has in a PDF), when present, is
   copied to `Generated/Bestiary/art-overrides.json` for matching art on the device (below). The import
   handles no art itself.
6. **Glossary.** `CompendiumIndex` reads the Item packs of both systems (an Item pack is indexed on first
   use) and records every glossary ID the import links to. Each creature gets a `LinkTable` from
   `<kind>:<shown text>` to a glossary ID: spells and items by their compendium source (or, without one, their
   embedded copy, `<creature key>.<item _id>`), Strike effects by the creature's own action or the ability
   glossary, and traits as `trait.<game>.<slug>`. `GlossaryBuilder` then turns the linked documents into
   `GlossaryEntry` values (name, category such as "Spell 3", traits and their links, rules text, with spell
   cast, range, area, targets, defense and duration lines first, from `SpellDetails`, whose `fields` other
   importers use too, as Pawn Shop's spell cards do), follows their links one more level, and
   stops: everything a card links to, and everything those entries link to, is in the glossary. Trait text
   comes from `traitDescriptions` in the system's `src/scripts/config/traits.ts`, else
   `PF2E.TraitDescription<Slug>`, dropping a trailing `-value` (reach-10, deadly-d10); Starfinder prefers
   `sf2e-overrides-en.json`.
   **Player compendium.** For PC cards, `PlayerCompendium` also links every document in the player-facing
   Item packs of both systems (spells, feats, class features, actions, ancestry features, heritages and
   equipment), so they and the traits they link to are in the glossary. It writes `glossary-index.json`:
   `GlossaryIndex` keys `<game>:<kind>:<normalized name>` (kinds spell, ability, item and trait) to glossary
   IDs. Names are normalized by `GlossaryIndex.normalize` (lowercase, apostrophes dropped, other punctuation
   as spaces), so "Healing Potion, Moderate" and "Healing Potion (Moderate)" meet; on a clash the remastered
   document wins.
7. **Output.** `Generated/Bestiary/index.json` holds a summary of every creature. There is one
   `packs/<game>.<pack>.json` per pack, plus `conditions.json` and `Generated/import-report.md`. Keys and arrays are sorted, so the output is deterministic.

## Battle cards (`BattleCards`)
- Moved from Turnkeeper's `TurnkeeperUI`: `CardContent` (a presenter's stat block as lines), `CardLine` and
  `CardLineView` (segments with links and changed numbers), `TraitChips`, `GlossaryContext` and `GlossaryPopover`
  (links two deep, URLs of the `tabletop-glossary` scheme), `RulesTextLines`, the player-character lines, and
  `Fonts`/`FontName` (Roboto and the action icons, registered from TrueType, OpenType or WOFF2 files, which Core
  Text reads directly). The Paizo-styled fronts and backs
  were not moved.
- Action icons come from Paizo's Pathfinder-Icons font (Paizo Compatibility License), which each app copies
  unaltered from its private `Artwork` submodule into `Generated/Fonts`; the font is never committed here.
  `ActionIcons` (in `Bestiary`, so every app can share it) names the font and maps each `ActionCost` to the
  font's private-use code point (U+E900 to U+E904), which needs no ligatures, and to Unicode stand-ins (◆ ◆◆
  ◆◆◆ ◇ ⤾). `ActionGlyph` draws the icon at 0.97 times the text size, 0.075 of it below the baseline, matching
  the pf2e action font it replaced, and falls back to the stand-ins when the font isn't registered.
- `BattleCard(creature:template:conditions:textSize:scrolls:)` presents the creature and draws
  `PathfinderCardFront` or `StarfinderCardFront`.
  `CardBack(name:game:traits:art:)` draws `PathfinderCardBack` or `StarfinderCardBack` at a 0.7 aspect ratio
  around the art view the app passes.
- A card's text is as wide as the card whether or not its scroll bar shows, since a bar that takes space would move
  the text, and the level with it, as the card is resized. Its pieces are read once and kept (`CardArtCache`).
- `CardArtPieces` reads `<name>.png` from the app's folder (the `cardArt` environment value) and returns nil for a
  missing piece; each view draws a gradient, a stroke or a shape instead. `manifest` lists the 20 pieces and
  their paths in the packs: Fantasy GUI (parchment `bg_01`, frames `slot_03`/`slot_04`, ribbon `text_bg_03`), Heroic
  UI (rule `el_28_01`, elite frame `el_29`, drawn at a third of its size so its corners stay small), Shields Badges
  (`ShieldsBadges_04_a`), Legendary Battlegrounds (`bg_01`–`bg_05`) and Space Depot UI (`bg`, `bg_big`, corners
  `frame_01_03`–`06`, `button_01_04`, `ava_04_04`). Frames are stretched by cap insets of 60 points.
- `CardBackdrop(traits:)` picks the landscape: the first of undead/spirit/ghost/incorporeal (ruins), fiend/fire/
  demon/devil/daemon (lava), cold/ice (snow), earth/dragon/giant (canyon), else meadow. Fantasy Locations' scenes
  are separate sprites placed by their PSDs, so they aren't used.
- `NameRibbon` centers the name at 27% of the ribbon's height, the middle of its banner (rows 0–123 of 225).
  `TerminalPlate` fills an `ElongatedHexagon` (points at half its height) with near-black glass, `Scanlines` every
  3 points, a cyan edge with a glow, and the name in semibold monospaced cyan with two glow shadows and a `_`.
  `ElongatedHexagon`, `Scanlines(color:)` and `starfinderCyan` are public (R5.2).
- `ConditionTags` (after `TraitChips` on both fronts) draws the presenter's conditions as capsules with
  `ConditionLabel`'s text and color (moved from Turnkeeper's strip chips). A tag opens a `GlossaryPopover` of
  `GlossaryEntry(id: "condition.<slug>", category: "Condition")` built from `BestiaryStore.condition(_:)`, when
  the bestiary has the condition and links are open; persistent damage and reminders have no entry.
- `InteractiveBattleCard(front:back:)` owns the flip state, the 3D flip and full screen. Icons
  (`arrow.triangle.2.circlepath`, `arrow.up.left.and.arrow.down.right`, and in full screen
  `arrow.down.right.and.arrow.up.left`) are toggled by a tap gesture on the card's background, which links and
  tags, being buttons, win over; `onContinuousHover` shows each icon while the pointer is within a corner of a
  fifth of the card. Full screen is a `fullScreenCover` on iOS. On the Mac it's an overlay filling the window of
  the nearest `battleCardFullScreenHost()` (the app applies it to window and sheet roots; the card passes its
  glossary, card art and art loader along), or a large sheet without one. The host hides the window's toolbar
  while a card is full screen. `FullScreenFit` lays the card out at 440 by 440 / 0.7 points (Field Guide's
  column width, and the card back's proportions) and scales it to fit the space, so the text grows with the
  card instead of running in long lines at its column size. On the Mac the scale stops at 1.3
  (`FullScreenFit.maximumScale`): read from close by, a card filling the window had text twice its size. A pinch (`MagnifyGesture`, past 1.2 to
  open, under 0.8 to close) and Escape work too. Callers reset a card's flip with `.id(_:)`.
  `hasBack` is the app's answer to whether the creature has art (tabletop-kit#36), from the same lookup that finds
  the picture. The kit doesn't load the picture to find out: the flip icon would come late, and every card would
  load a large picture nobody asked for. It is a value rather than an initializer without a back, since a change of
  initializer is another view to SwiftUI, and a card open full screen would close when its art arrives.
- `battleCardFullScreen(isPresented:front:back:)` opens a card from a page that doesn't show it. It and
  `InteractiveBattleCard` share `CardFullScreenPresenter`, which closes the card in its host when the page is left.
  The host records which presenter's card it holds, and only that one dismisses it: an arriving page presents its
  card before the leaving page disappears. The flag belongs in the page's own state (a cover doesn't reset it), and a
  page whose card's content changes needs a new identity, since a host draws the card when it opens, and again only
  when `hasBack` changes.
- `ArtPicture(path:)` draws a `CGImage` at full size from the `artPictureLoader` environment value, a closure the
  app sets (Turnkeeper reads its art store, Field Guide its art model), with a progress view while it loads.
- `CardArtCopier.copy(from:to:)` copies the manifest with `ArtPieceCopier`; the `CardArtImport` executable runs it. The
  pieces take 9.3 MB.

## Pieces of the packs (`ArtPieces`)
- `ArtPiece` is a piece's name, pack path, finish, largest side and patches. `CardArtPieces.Piece` is the same type.
  An app's extra pieces are a JSON array of them (`ArtPiece.list(at:)`; `finish` and `largestSide` are optional).
- `ArtPieceCopier.copy(_:from:to:)` finds each piece, matching each path part without regard to case, scales it down to
  its largest side, patches it, reduces it to its shading if that is its finish, writes a PNG and returns the missing
  pieces.
- `ArtShading.shading(of:)`: each pixel's brightness over the mean brightness of the pixels with alpha above 16%, held
  between 0.25 and 1.9, times mid gray; alpha kept. `tinted(_:with:)` lays a shading over a color in overlay, pixel by
  pixel, since blending in a graphics context would thicken soft edges. Mid gray gives the color itself.

## Painted skins (`PaintedSkins`)
- `SkinID.resolve(_:)` picks the skin from the style, the game and the skins whose art is complete. `SkinCatalog` is an
  app's tables and extra pieces; it decides completeness and makes the `Skin` that goes into `\.skin`.
- A `SkinTable` gives a `SkinSlot` (string-backed) a `SkinFace`: layers behind the content and in front of it, the ink,
  the ground the ink sits on (the pieces' mean color, measured from the packs) and a shape. A face computes its
  contrast and color scheme from that, so tests need no view. Row states and button roles are slots of their own.
- A `SkinLayer` is a piece, a shaded or tinted piece, a color or a line, with caps, the most points tall the whole piece
  is drawn, and a middle that is stretched, tiled or covering. `SkinSlice` works out the scale and the caps. Parchment's
  panel is stretched: its paper's middle doesn't repeat, and tiled it shows as a grid.
- `SkinArtManifest` lists the shared pieces. It only grows, since an app's kit and its `Artwork` submodule don't move
  together, and each pack path is one whole literal, which toolkit-artwork's `sync.py` reads.
- `SkinArt` decodes each piece once and keeps tinted copies in an `NSCache` of 64 MB.
- A painted toggle has a style of its own (`skinToggle`): a `ButtonStyle` can't see whether a toggle is on.
- A component is given the app's flat drawing as a closure over the view and shows it when its slot has no face.
  `skinFace(_:tint:flat:)` is the general one. Painted, the face is a background and an overlay.
- A painted button is sized by a hidden system button in the same style, since a `ButtonStyle` loses the system's
  padding; a menu by a hidden menu, which on the Mac has an arrow. The hidden ones take no taps and no shortcuts.
- A disabled button, toggle or menu has no plate (tabletop-kit#197): its label, and an outline with rounded corners
  where the plate would be, are drawn at full strength in `SkinUnavailableInk`. That is the secondary ink of the face
  the button lies on (`\.skinInk`, looked up where it is drawn), which reads there at 4.5 to 1 as every ink does on
  its face; on no face, the background's, where a painted page's content lies; in a skin without a background, the
  system's secondary color. A plate faded to half under a title faded to half, as it was, left the title unreadable
  on Starship's cyan, and no fading of the plate alone holds 4.5 to 1 over a ground the button doesn't know. The
  outline is 1.5 points, and 2.5 for the primary role, so a disabled toggle still shows whether it is on. A label
  that sets a color of its own keeps it, and the app answers for that color on the ground.
- `skinInk(_:flat:)` gives text a face's secondary or accent ink. It has to be asked for: a `Text`'s own
  `.foregroundStyle(.secondary)` is half the primary ink whatever levels it inherits, and a `Link` ignores the tint.
  The ink is a style (`SkinRoleInk`) that looks up `\.skinInk` where the text is drawn, not where it was asked for
  (tabletop-kit#196). A form finds its rows by running the bodies of the views that make them, in the form's own
  environment: on the Mac before a section's `GroupBox` is around them, and anywhere when the rows are taken apart
  (`Group(subviews:)`) before each gets its face. A row that is itself `quiet()` or `skinInk(_:flat:)` would pick the
  background's ink there. Painted or flat is still decided where it was asked for, which is the same on both. A
  view of an app's own that reads `\.skinInk` or the color scheme in its body, as a whole row, still gets the
  form's.
- A face sets one foreground level, the primary ink. With a second, macOS fills bordered buttons and pop-ups with it,
  under text in the first. A face that doesn't shadow its text has no shadow effect at all, as a panel may hold a web
  view or a whole page.
- A bar's face runs on under the status bar and the home indicator (`runsUnderSafeArea`), as the system's does.
- A layer can be cut to a shape of the view it is in: a Starship row is a rounded piece reaching out past the view, cut
  to a hexagon, with an outline drawn around it. Parchment's banner is the title's ribbon with its tails cut off. A
  row's content isn't cut, so the app pads it clear of the points.
- A row's look (`SkinRowLook`) and tint are the caller's. Each state shades the tint (`SkinLayer.shade`), so one color
  gives three; brightening stops short of white. `SkinFace.ink(_:)` picks the first of its inks that is readable on the
  tint. A row's last two are white and black, one of which is readable on any color.
- `skinForm(_:)` paints a grouped `Form` (R5a.23). On the Mac a grouped form draws each section as a `GroupBox`, and
  ignores `listRowBackground`: the form gets a `GroupBoxStyle` that paints the edge's face around the section, padded
  by its frame's overhang (half a stud plus the reach) so neighbors' frames don't touch. A `GroupBox` inside a section
  is given the system's style back, label and all.
- On iOS a section has no view of its own, so each row paints its part of the face with `skinFormRow(_:edge:)`. Every
  row draws the same face, as tall as the whole section, moved up by the rows above it and cut to its own
  (`SkinFaceSlice`), so a stretched middle and tiled rails run on across rows. The rows' heights are kept per section
  in the form's `SkinFormLayout`; a row not laid out yet counts as the average. The caller names the row's section,
  index and the section's row count (`SkinFormRowPlace`), since a row can't know them. iOS rounds a section's corners
  and clips its rows to them, so corner studs and brackets don't show there.
- `skinPopover(flat:)` paints through `presentationBackground`, which is outside the content's environment, so it hands
  the skin on.
- A sheet, popover or cover attached inside a painted face inherits the face's ink and color scheme, over the
  system's ground: its content needs `skinPopover`, or it has to be attached outside the face. The full-screen card's
  host hands on only the glossary, card art and art loader, not `\.skin`.
- `skinListRow(_:look:tint:on:flat:)` paints through `listRowBackground`. A row's background sees only the environment set above
  the list, so the row reads `\.skin` in its content and hands it on, and one list can mix skins. It lies on the
  ground's color, which hides the system's selection at the face's corners.
- `SkinPage.swift` holds the page's helpers (R5a.24). `quiet()` is `skinInk(.secondary)`, `.secondary` in Flat.
  `skinnedPage(bar:)` hides the scroll background and puts `SkinBackground` behind the page; `.painted` fills the
  navigation bar (the Mac's window toolbar) with the bar face's ground, `.clear` leaves it clear in light ink on iOS
  and gives the page the background face's color scheme, or iOS draws the large title black on it in light mode.
  Every bar with a ground goes through `filledBar(_:scheme:)` (`FilledBar.swift`), which is public for an app that
  fills its own. Before iOS 26 it sets the bar again whenever a page with one has gone, because iOS 18 forgets the
  bar's color scheme after Back within a navigation stack: a shared count of such pages takes a trace off the ground's
  opacity (`BarNudge`), the change that makes SwiftUI set the bar.
  Neither sets a tint, but SwiftUI gives the items of a filled bar with the dark color scheme a light one, and a sheet
  attached to a toolbar item inherits it: Cancel, Done, a link and a switch that is on are white on white. The color
  scheme itself doesn't reach the sheet, so resetting that doesn't help. A sheet attached to the page is fine; one on
  the item needs `.tint(nil)` or `systemLook()` on its content. The kit can't do it for the app, as a page's modifiers
  don't reach what a toolbar item presents (by reasoning, not tried). Seen on an iPhone and an iPad with iOS 27.2
  (tabletop-kit#207); a bar without the scheme, and a clear one over a light page, didn't leak there. iOS 18 and 26
  weren't tried.
  `systemLook()` gives a sheet Flat, no skin ink, no foreground style, no tint, and the color scheme that
  `recordingDeviceColorScheme()` kept in `\.deviceColorScheme` above the face; with none kept, the one it is in.
  The face's ink is taken away with `foregroundColor(nil)`, the one call that removes a foreground style instead of
  setting one (tabletop-kit#201). Any style set in its place, `Color.primary` as before or `.foreground`, is also
  the color of whatever has a color of its own only while none is set: on the Mac a `Link`, a borderless and a
  link-style button, and in Chronicle Keeper's sheets on an iPhone a form's gray text and a destructive button's red.
  The hierarchical `.primary` doesn't reset anything: it is the first level of the face's ink. A test draws the three
  text levels, the tint, a link and two buttons inside the system look on a face, and compares each with what is
  drawn off a face, on the Mac.
- `SkinArtImport PACKS OUTPUT [EXTRA_PIECES.json]` copies the manifest and an app's pieces, 1.2 MB without any.
- `SkinCatalog.encodedData()` and `SkinCatalog(data:)` write and read the format in `skin-data-format.md` (R5a.25).
  The coding is written by hand in `SkinData.swift` and `SkinData+Layers.swift`, so the file is readable and every
  field is written; a slot map is an object keyed by the slot's raw value, and a decoder refuses a key, a kind or a
  format it doesn't know. `SkinArtImport` writes no such file: only the app knows its own faces.
- `SkinStyleSetting.swift` holds the Style setting (R5a.26). `SkinStyleSetting` is the app's key and its standard
  style; `.app` is "style" and Painted, the key Field Guide and Chronicle Keeper already use (Turnkeeper passes its
  own "boardStyle", so nobody's choice is lost). `SkinCatalog.offersStyle(in:)` is `completeSkins(in:)` not empty.
  `SkinStylePicker(_:isOffered:)` is a menu-style `Picker("Style")` over `SkinStyle.allCases` on `@AppStorage`
  under the setting's key, and nothing when not offered; `SkinStyleCommands` puts it after the View menu's sidebar
  items, on the Mac and, if the app wants, in an iPad's menu bar. The app reads the style for its skin with
  `@AppStorage(setting)`, the kit's initializer that the picker uses too, so the two can't disagree on the key or
  the standard style.
- `SkinPalette.swift` holds a skin's palette (R5a.27). `SkinPalette.of(_:)` gives one per look and `Skin.palette`
  reads it; they are fixed per look rather than faces in the tables, since no app changes them. Flat's is nil, not
  the system's colors: those change with the light and dark appearance, which a `HexColor` can't. `palette` is
  `@_disfavoredOverload`, so Turnkeeper's own `Skin.palette`, of its own type, stays the one its code calls.
- `PaintedPage.swift` (R5a.28): `paintedPage(_:)` and `paintedSheet(_:)` take a `PaintedPageContent` (`.form`, the
  default, or `.list`). Where the skin has a background and a section face, and the content is painted on this
  platform (`isPainted(on:)`: a list only on iOS), they apply `skinForm(.section)`, the bar on iOS (inline title, the
  bar face's ground and color scheme, `PaintedLine` under it from the palette), a sheet's `presentationBackground`,
  `recordingDeviceColorScheme()` and `\.isOnPaintedPage`. The app sets `\.skin` above them; Turnkeeper's own
  `paintedPage()` adds its game's skin around the kit's. `@PageSkin` is `PageSkin.resolve(_:isOnPaintedPage:)`: the
  environment's skin on a marked page, unless Flat. `PageSkinReader` hands it to a closure.
- `PaintedControls.swift`, `PaintedRows.swift` and `PaintedButtons.swift` hold the controls (R5a.29), each painting
  by `@PageSkin` and returning its content off a painted page. Inks come from `\.skinInk`, which the section's face
  sets. `PaintedType` is Roboto Condensed Bold (BattleCards' font, named by its PostScript name since PaintedSkins
  doesn't import BattleCards), 17 points on iOS and 13 on the Mac; an app that doesn't bundle it gets the system's.
  The choices are functions the tests call: `PaintedAccentFont.font`, `PaintedInk.prompt(on:)`, and
  `PaintedButtonKind.role(in:)` and `ink(in:)`. A destructive or danger button is a second `Button` made inside a
  `PrimitiveButtonStyle`, since a destructive button's red comes from its style. `paintedMenu()` gives a `Menu` the
  button menu style and a `ButtonStyle` that draws the Mac's chevron; on iOS the label brings `MenuChevron`.
  `PaintedBarItem` hides iOS 26's shared glass background behind a painted item and fixes its size. Every public
  `View` and `Text` extension is `@_disfavoredOverload`: Turnkeeper's own copies keep compiling until it drops them.

## About screen (`AppNotices`)
- `AboutInfo` holds what differs per app: its name, a one-line description, credits, a contact link
  and, if the app has one, a link to its privacy policy. It builds
  the Community Use Policy notice from the name, and `trademarkNotice` is the Compatibility License's line. The
  policy's wording is fixed, so tests compare it word for word.
- `AboutView` is a `Form` of the description, the version, the notices, the credits and the links, for an iPad sheet.
  The version is the app bundle's own, as "Version 1.5.0 (627)", in text that can be selected, so a tester can say
  which build they have. The Mac's panel shows it by itself.
- On the Mac, `AboutCommands` replaces the app menu's About item with the standard About panel, whose credits are
  `AboutInfo.panelText`: the same content as plain text, links written out, then each license's full text.
- On the iPad, `AboutCommands` replaces the same item, whose default opens an empty window, with one that opens
  `AboutWindow`: a scene the app adds beside its own, showing `AboutView` with a Done button that closes the
  window. It takes no links or files (`handlesExternalEvents(matching: [])`), so they still reach the app's
  windows.
- `AboutInfo.licenses` are `LicenseText`s (title and full text). `LicenseText.all(in:)` reads every `.md` and
  `.txt` file in a folder the app bundles, sorted by name, each titled by its file name; `AboutView` lists them in
  a Licenses section, each opening on its own page. Both the panel and `AboutView` show text as it is, so
  `MarkdownPlainText` turns a `.md` file into plain text when it's read: headings, emphasis and code lose their
  markup, links become "text (URL)", table rows become lines of cells joined by " · " (the separator row is
  dropped), bullets become "•", and a line of 72 characters or more is joined with the plain line after it, since
  files wrap paragraphs by hand.
- Prepared licenses (R6.5): an app's import step runs `swift run LicenseTextTool <folder>` (or calls
  `LicenseText.prepare(folder:)`) after copying the license files, which writes their plain texts to
  `licenses.json` in the folder. `AboutInfo.licensed(by:)` reads that file (`LicenseText.bundled(in:)`) and falls
  back to the text files when it's missing or unreadable. Apps keep their `AboutInfo` in a `static let`: as a
  computed property it was rebuilt on every evaluation of the app's `body`.

## Empty window (`AppNotices`)
`EmptyWindowView` is a `ContentUnavailableView` with the title and symbol as its label, the message as its
description and the two buttons in an `HStack`. The app passes the title, symbol, message, whether a drop is over the
window, and the two actions; it keeps its own drop handling and only hands the highlight over. An outline in the
accent color is overlaid while `isDropTargeted`.

## Test support (`ArtExtractionTestSupport`)
The drawing helpers that Pawn Shop's tests had, made public so that both packages' tests use one copy:
`makePDF`, `rawPDF`, `strokeOutline`, `drawText`, `artImage`, `DrawnPawn` and `writePawnPDF`, `DrawnToken` and
`tokenPDF`, `DrawnCard`, `writeCardDeck` and `writeSplitDeck`. `RealPDFs`, which finds `TestData` next to the
package that runs the tests, stays in each package's tests.
