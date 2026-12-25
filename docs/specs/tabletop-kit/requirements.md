# Tabletop Kit: requirements

Swift libraries shared by Pawn Shop, Turnkeeper and Field Guide, on macOS and iPadOS. The apps may not ship
Paizo's art, so each reads it from PDFs the user bought: pawn and token boxes and Battle Cards decks. Tabletop
Kit holds that reading in one place, along with the creature data and battle cards that Turnkeeper and Field Guide
share. It contains no Paizo art or text.

## R1 Finding art in PDFs (`ArtExtraction`)
- R1.1 Runs on macOS 15 and iPadOS 18, using only PDFKit, Core Graphics and Core Text.
- R1.2 Every pawn printed with a cut outline is found from the outline, named from the label printed inside it,
  and sized (small, medium, large, huge) from the outline. Pawns printed sideways are turned upright.
- R1.3 Each pawn's back is taken from the mirrored position on the following page; when there is none, the back
  is the front mirrored.
- R1.4 Art is fingerprinted so that copies of one painting (on one page, or reprinted in another product) can be
  recognized, while pawns with the same name and different art are kept apart.
- R1.5 Round tokens are found from the circle their art is clipped to, sized from the cut circle (up to 1"
  medium, 2" large, 3" huge, larger gargantuan), and named from the label on the mirrored back page or the name
  along the rim. The token's art can be drawn alone, without the page background, cut line or printed name.
- R1.6 Battle Cards decks (a PDF, or the folders it is in, named "… Battle Cards"; one PDF or a FRONT/BACKS pair)
  give each card's creature: the last picture of its own that the art side draws, transparent around the figure,
  with its name, size and traits read from the stat block. Hazards, continued stat blocks and rules pages are
  skipped.
- R1.6a Item decks (a PDF, or the folders it is in, named "… Deck" or "Deck of …", other than spell, condition,
  NPC, rules and other decks without art; one PDF, or a Fronts/Backs pair even when the two names differ in more
  than the side) give each card's item art the same way, named from the card: the capitals before "ITEM n" or
  "MINOR/MAJOR/GRAND GIFT", else the first lines when all in capitals or all in title case. Pages naming the
  deck or its instructions are skipped. Deck of Endless Treasure prints the art beside the name on one page.
- R1.6b Item decks sold as pictures (a folder of `…Fronts<n>.jpg` and `…Backs<n>.jpg` in an item deck's folder,
  such as Weapons & Armor) give each back's item cut out of the background all backs share, named from the
  title across the top of its front. The pictures are kept in the library, as token art is.
- R1.7 Pawns printed without cut outlines (the second half of Monster Core Pawn Box, Dawn of Flame) are found
  from their pictures: each picture with its own transparency is a pawn, named from the label under it, its back
  the same picture mirrored on the following page. Covers and ads, whose pictures stand among titles, blurbs and
  lists, give no pawns. Pages that are a single flattened image with no text (the second half of NPC Core Pawn
  Box) give no pawns and are reported as unreadable.
- R1.8 A product's readable title comes from its file name: "PZO1234 Pathfinder Pawns- Bestiary Box PDF.pdf"
  becomes "Pathfinder Pawns: Bestiary Box".

## R2 The art library (`ArtExtraction`)
- R2.1 A library of PDFs and the art found in them is kept in a folder the app chooses, between launches.
- R2.2 A PDF is added either kept (the library copies it, so the art survives the original being moved; Pawn
  Shop) or referenced (the library remembers where the file is, without copying it; Turnkeeper and Field Guide
  referencing Scrollkeeper's downloads, so the iPad holds each PDF once).
- R2.3 A referenced PDF that has been deleted, moved or can no longer be opened is reported as missing, with the
  art that came from it, so the app can tell the user which PDFs it needs back. When the file returns, its art
  is available again without importing it anew.
- R2.4 Adding a PDF that is already in the library changes nothing, except a PDF in which nothing was found: it is
  read again once by each newer version of the reader.
- R2.5 Art printed in several products is stored once, with every product that prints it. Where a Battle Card and
  a pawn show the same painting, the sharper picture is used.
- R2.5a Item art is never merged with creature art of the same name, and matching creatures never picks it;
  items are matched by name, then without their grade or potency ("Healing Potion (Minor)", "+1 Striking
  Longsword").
- R2.6 Each piece of art can be drawn alone, upright, on a transparent background, at a requested size.
- R2.7 Folders can be watched, such as Scrollkeeper's downloads: the PDFs of art in them that the library
  doesn't have are added by reference on request, with progress. Watching a folder again restores access to the
  PDFs last seen in it, such as after the app moved into the App Sandbox.
- R2.8 A token's art is kept as a picture when its PDF is added, so it stays available when the PDF goes
  missing. Other art is drawn from its PDF when asked for.
- R2.9 Art with no name printed is left out of the library.
- R2.10 The apps share a store over the art library (`CreatureArt`): importing a watched folder or chosen PDFs with
  progress and a summary, a catalog of the art (name, game, whether a remastered product prints it, whether it is
  a token, whether it can be drawn, the PDFs printing it) and of the PDFs (missing or not), and pictures drawn off
  the main thread.
- R2.11 Art has IDs every device derives the same way, and the library moves into the App Group shared by Pawn
  Shop, Turnkeeper and Field Guide: see `docs/specs/shared-libraries`.

## R3 Test support (`ArtExtractionTestSupport`)
- R3.1 Draws small PDFs laid out like Paizo's (pawns with cut outlines and labels, tokens, Battle Cards decks), so
  the libraries and the apps can be tested without Paizo's PDFs.
- R3.2 Tests that read real Paizo PDFs run when a git-ignored `TestData` folder holds them, and are skipped
  otherwise.

## R4 Creatures (`Bestiary`, `CreatureImport`)
- R4.1 Creatures (`Bestiary`, `CreatureImport`): the creature model, stat-block presentation and rules shared by
  Turnkeeper and Field Guide, imported from the pf2e system repository (every NPC and complex hazard, the
  conditions, and a glossary of what the creatures link to), and art from the art library matched to creatures by
  name. Running the import twice on the same input produces identical output.
- R4.2 A creature's immunities include those its traits grant by their rules text, even when the source data
  leaves them out: constructs (bleed, death effects, disease, healing, nonlethal attacks, poison, spirit, vitality,
  void, and the doomed, drained, fatigued, paralyzed, sickened and unconscious conditions), mindless creatures
  (mental) and swarms (the grabbed, prone and restrained conditions). Each immunity shows once. Undead get none,
  since their trait's text grants none.
- R4.4 Damage and roll formulas that refer to their own document's data (`@item.rank`, `@item.level`) print as
  dice once the importer says what those are worth: a rank 2 spell's `floor(@item.level/2)d6` is "1d6". A
  formula that refers to something only known in play (the character's level or ability modifiers, a weapon's
  damage dice) prints pf2e's label when it has one, as Foundry does; without one, a formula on the character's
  level is described as the books do ("1d6 per level", "1d6, increasing by 1d6 at 3rd level and every 2 levels
  after", "half your level", "1d4+1, increasing by 1d4+5 at 3rd level and every 2 levels after"), and any other
  reference is named in words ("your Strength modifier", "your Medicine proficiency rank"). A damage type the
  player chooses is left out; the text around it says what to choose.
- R4.3 A creature's health can be described to players without numbers: Unharmed (full), Healthy (76–99%),
  Injured (51–75%), Bloodied (26–50%), Near Death (1–25%) and Down (0 HP or less).

## R5 Battle cards (`BattleCards`)
- R5.1 A creature's card front shows its stat block with the template and conditions applied, in a look of its
  own, not Paizo's Battle Cards': Pathfinder on parchment in a stone frame, the level on a heraldic shield and gold
  rules between sections; Starfinder on a dark panel in steel corner brackets, the name on a cyan bar and the level
  in a hexagon. An elite card adds a thin gold frame. Linked words open glossary popovers, two deep.
- R5.2 A card back shows the creature's art (from the user's PDFs, supplied by the app) with its name: Pathfinder in
  a painted landscape picked by its traits (undead and spirits in haunted ruins, fiends and fire on lava, cold in
  snow, earth, dragons and giants in a canyon, the rest in a meadow), its name centered on the banner of a parchment
  ribbon; Starfinder glowing on a dark texture, its name on a terminal plate, an elongated hexagon of dark glass with
  scanlines and glowing monospaced type. The plate's shape, its scanlines and its cyan are public, for an app's own
  terminal rows (tabletop-kit#152).
- R5.3 The cards are drawn with UI art from the user's own Rexard packs, which can't be published: `CardArtImport`
  copies the pieces from the packs into an app's folder at build time, and the app passes that folder to the
  cards. Without a piece, the card draws plain color in its place.
- R5.4 A card front shows the creature's conditions as colored tags under its traits ("Frightened 2", "Bleed 1d6").
  Tapping a tag shows the condition's rules text in a glossary popover.
- R5.5 An interactive card shows the front and back of a creature and lets the user flip it and show it full
  screen. Tapping empty card area shows or hides two corner icons: flip (top right) and full screen (bottom
  right); with a pointer, each icon shows while the pointer is over its corner. Taps on links and trait or
  condition tags go to them, not to the card. Full screen opens with the icon or a pinch out, on the face that's
  showing, and closes with its icon, a pinch in or Escape; flipping works in it too. Full screen shows the
  largest card of a card's proportions that fits, with its text scaled up with it (on the Mac to at most 1.3
  times its size in a column, centered on black), and on the Mac nothing of the
  window, such as its toolbar, shows over it. A page that doesn't show the card can open it full screen too.
  A creature without art has no back: its card shows no flip icon, and one that is turned over when its art goes
  away shows the front again, and stays there when the art returns. Known: art that is chosen but not on this
  device yet counts as art, so its back is empty until it arrives.
- R5.6 The apps share one view that loads a creature's art at full size from a loader they supply, so a card
  back's art is drawn the same way in each.

## R5a Painted skins (`PaintedSkins`, tabletop-kit#124)
- R5a.1 The apps can be painted with art from the user's own Rexard packs: Parchment for
  Pathfinder, Starship for Starfinder. The user's choice is the style, Painted or Flat; each app keeps it under its
  own key and decides what an unset one means.
- R5a.2 A skin changes how a screen is painted, not what is on it or where: no component changes a view's size, its
  title, its identifiers or what VoiceOver says. In Flat a component shows exactly the app's own drawing.
- R5a.3 The apps share the tables, the list of pieces and the components: background, bar, title, panel, row, number
  box, portrait, chip, gauge, list row, button, toggle, menu, the ground of a popover and a grouped form's
  sections. Each app adds its own slots, faces and pieces.
- R5a.4 A skin is whole or it isn't used: without every piece a game's skin needs, that game is Flat. One app's missing
  piece doesn't matter to another app, nor one skin's to the other skin.
- R5a.5 Text on a face has a contrast of at least 4.5 to 1: primary, secondary and accent ink. Everything inside a face
  gets the color scheme its ink needs, in light and dark. With Increase Contrast faces are outlined. A disabled
  button, toggle or menu still reads as disabled, and its title keeps 4.5 to 1 on the face it lies on
  (tabletop-kit#197): it is an outline without a plate, in that face's quiet ink.
- R5a.6 A skin can be set on any part of a screen, and two can show at once.
- R5a.7 A panel can be any height: its corners keep their proportions.
- R5a.8 No Rexard art is in this repository, in tests either. `SkinArtImport` copies the pieces from the packs into an
  app's folder.
- R5a.9 Rows are name plates: carved stone in Parchment, crimson unless the app asks for another color, and hexagons in
  Starship. An app can have a list in Parchment's paper banners instead, also in its own color; Starship draws its
  plates for them. A row's ink is the one that reads on its color. Parchment's red and gold are the Player Core's
  (crimson 5A1312, gold DDBC75, from its chapter tabs): the stone, the selection's frame and edge, the accent ink and
  the list header, a plain band of the red. A chosen banner has two lines, gold outside and red inside, since the paper
  and the page behind it are too far apart for one color: each line has at least 3 to 1 against the ground it faces.
- R5a.20 An edge says what it holds: `subject` is the one thing a pane shows, `section` a part of a screen that holds
  many things, `note` words or a part of a larger thing. The three differ in every skin. Frames don't nest, and state is
  never shown by an edge. A frame's corners keep their size at any height, its rails repeat rather than stretch, and it
  takes no space. A panel narrower than 480 points has its whole outline, thin, without studs or brackets: by its own
  width, as a Mac's size class is always regular. An app may pad by the edge's insets (`skinEdgePadding`), zero in Flat:
  the one place where a style moves content. The content sits at the top of that room, also when it turns out shorter
  than it reported.
- R5a.21 A level hangs on a pennant (Parchment) or in a hexagon (Starship); a standing (symbol, number, name, status) on
  a banner or an octagon plate. A standing takes the width it is offered, from 88 to 118 points, and its words shrink
  with it; a row that doesn't fit is the app's to scroll or wrap. A banner's words stay on its cloth, inside its border
  and above its point, a name wrapping to two lines before anything is cut; a plate centers them. VoiceOver says what
  the flat drawing says. Flat keeps the app's own size.
- R5a.22 Edges, forms (group header, list header, field), levels and standings are groups an app opts into, each with
  its own faces and pieces. An app that doesn't ask for a group is never Flat for want of its art, and the import
  doesn't report that group's pieces as missing. An app can ask which pieces a skin lacks.
- R5a.23 A grouped form keeps the system's rows, swipe actions, reordering and VoiceOver; painted, each of its sections
  has an edge's face, as one piece however many rows it holds, on the iPad, the iPhone and the Mac. Its headers and
  footers lie on the background and take its ink. A row takes its section's ink, also when the row is nothing but
  quiet or accent text (tabletop-kit#196). Two sections' frames don't touch.
- R5a.24 The apps share a page's helpers (tabletop-kit#152): quiet text in the face's secondary ink; a painted page
  with the skin's background behind it and its bar either in the skin's color or clear; and the system's own look
  for a sheet opened from painted content, in the device's color scheme, with the system's own colors for text
  levels, links and buttons (tabletop-kit#201). Flat, each leaves the page as it is.
- R5a.25 An app can write its skins as data (tabletop-kit#163), for a platform that can't read the Swift tables:
  everything it draws, its own slots and faces and the groups it asked for included, in a strict, versioned format
  (`skin-data-format.md`). The kit's tests keep fixtures of every case and of the arithmetic another reader ports.
- R5a.26 The Style setting works the same in every app with painted skins (tabletop-kit#191). It is a "Style" menu of
  Painted and Flat (`SkinStyle.title`): in the Mac's View menu, and on iPad and iPhone in the app's ⋯ or settings
  menu, beside the Accounts item (#190) when the app has one. It is offered only when a painted skin's art is all
  there. It is one setting for the whole app, kept under the app's key (Painted when never set), and takes effect
  without a restart.
- R5a.27 A painted page built of the system's `Form` or `List` (tabletop-kit#202, from Turnkeeper's #336) shares its
  helpers through the kit. A skin has a palette for what such a page draws beyond its faces: danger ink on a section,
  a destructive button's plate and its ink, the chosen chip, and the line under a bar and a section's header, which
  only Starship draws. Each reads at 4.5 to 1 where it is used. Flat has no palette: the system's own colors are used.
- R5a.28 An app marks a `Form` or `List` as a painted page or sheet. It gets the skin's ground, its sections as faces,
  and on iOS the skin's bar, with the title inline; a sheet's own background takes the ground's color. A `List` is
  painted on iOS only: on the Mac it keeps the system's look. The page's helpers paint by the page's skin, so a view
  that only inherits a skin, such as a sheet opened from painted content, stays as it was, and Flat changes nothing.
- R5a.29 A painted page's controls: a row's label in the face's accent and its value in full ink, a label and value
  read by VoiceOver as one element, a control the system tints in the accent, a text field in the skin's well with
  its prompt in the well's quiet ink in italics, a menu as accent text with a chevron, a switch, a level in the
  number box, a button on the skin's plate (a destructive one on the palette's darker plate in its red ink), a
  remove control in the palette's red, and a sheet's bar button as wide as its words. Flat, each is the system's own.

## R6a Empty window (`AppNotices`)
- R6a.1 A newly opened window of Pluck and Mapsmith, before a file is open, shows the same view: a title, the
  app's symbol, one line saying what the app does with the file and that it can be dropped, and the buttons Open…
  and Open from Scrollkeeper…, in that order, side by side.
- R6a.2 The window is outlined while a file is dragged over it.
- R6a.3 The buttons carry no shortcuts: the File menu's Open… (⌘O) and Open from Scrollkeeper… (⇧⌘O) have them.

## R6 About screen (`AppNotices`)
- R6.1 Each app shows an About screen with the notice Paizo's Community Use Policy prescribes, word for word with
  only the app's name filled in, and the Paizo Compatibility License's line "Pathfinder and Starfinder are
  registered trademarks and copyrights of Paizo Inc."
- R6.2 The screen also gives a one-line description of the app, credits for the third-party content it ships,
  links to the policy and paizo.com, and where to reach the author, as the policy requires.
- R6.3 On the Mac it is the About panel, from the app menu; on the iPad, a sheet the app opens from a button, and
  a window of its own from the About item in the menu bar's app menu, which otherwise opens an empty window.
- R6.4 The screen lists the full text of every license the app's bundled content requires it to ship (such as the
  Open Game License, the ORC License and fonts' licenses), read from a folder the app bundles. On the iPad each
  opens on its own page; on the Mac the texts follow the credits in the About panel. A Markdown file shows as
  readable text, without its markup: a table, such as the condition icons' credits, shows one line per row.
- R6.5 The license texts are prepared when the app is built, and read once per launch: opening the app or a
  document never parses them.

