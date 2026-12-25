# Source attribution: design

## Module `SourceAttribution` (Foundation only)
- `CatalogEntry`: one book. `notice` quotes the book's notice; otherwise `noticeLine` builds
  `Title © Year, Publisher; Role: A, B, and C.` from `year`, `publisher` and `credits`. `missingFacts` names what a
  gap lacks. `includes` holds earlier works' notices (R1.4); an entry with only `includes` is a collection, credited
  by its parts alone (R1.7). `verified` is false for unchecked facts.
- `SourceCatalog`: the bundled `Resources/source-catalog.json`, looked up by `SourceTitle.key` over titles and
  aliases; refuses a title listed twice, unless the two are one book's printings under the ORC License and the OGL.
  `entries(for:)` returns both, `entry(for:)` the first.
- `SourceTally`: titles and counts, read and written as `title<TAB>count` lines.
- `NoticeWriter`: fills `Resources/orc-notice.md` and `Resources/open-game-license.md` (taken from pf2e's files,
  without their notices) and writes them to a folder; throws `AttributionError.unattributedSources` with every
  problem (R3.1), a credit above `longestCredit` (R1.8) among them, before any file is touched.
- `GapReport`: the markdown of R3.2.

## The bestiary's books (`CreatureImport`)
`BestiaryImporter` fills `ImportReport.sourceCounts` and `unsourcedCount` (R1.1) from `Creature.source` and
`LinkResolver.bookTitle(of:)`, which reads the document behind a glossary ID. A `GlossaryEntry` itself holds no book:
only the notices need it. The counts are plain data, so `CreatureImport` doesn't carry the catalog: the app's import
tool makes a `SourceTally` of them for `NoticeWriter`.

A text can embed another entry (`@Embed`), whose text is then printed in place and may come from another book.
`EmbedResolver` finds the entry, stops when one embeds itself, and remembers the books and what was left out. The
importer counts a record under each of those books too (`takeEmbeddedBooks`). An app that converts texts itself with
`RulesTextConverter(localizer:embedsFrom:)` does the same.

## Tool `SourceAttributionTool`
- `write SOURCES OUTPUT_FOLDER` for the importers that are shell scripts.
- `gaps USAGE_FOLDER REPORT` (`make attribution-gaps`).

## Filling the catalog
`scripts/seed-source-catalog.py` adds to the catalog without changing complete entries:
- `--licenses`: every notice in pf2e's ORC and OGL files, quoted, with the other publishers' lines of an OGL group as
  that group's `includes`.
- `--items`: an app's records; each new source becomes a gap.
- Adventure Path volumes the data titles "Pathfinder #N: …" become aliases of "Pathfinder Adventure Path #N: …".
- `--alias "DATA=>NOTICE"`: other titles, linked by hand.
- `--licenses` also makes the Pathfinder Blog a collection of the posts under "Paizo Blog" in pf2e's OGL file.
- `--books`: Scrollkeeper's download folder. An ORC book prints the notice it wants to be credited with ("please
  credit us in your product as follows: …"); a gap whose book is there gets that notice, quoted and verified. A
  notice cut short by a column or page break, or longer than a credit line, is left for hand filling. Run
  `swift test --filter SourceAttributionTests` before every push that changes the catalog.
- `--scrollkeeper`: Scrollkeeper's scraped `metadata.json` (account data, kept in `tmp/`) fills the year and authors
  of the gaps left, unverified, and the ORC license for sf2e and for books from 2024 on (Paizo's books are ORC from
  the Remaster).
