import ArtExtraction
import ArtExtractionTestSupport
import Foundation
@testable import SharedLibraries
import Testing

/// An image deck read on macOS 27.3 named some items in Cyrillic lookalike letters (#211). Raising
/// `imageDeckVersion` reads it again under Latin names, and what the user gave those items stays with them.
/// Serialized: reading a picture holds a concurrency thread for the whole Vision call (see TextRecognitionProbe).
@Suite(.serialized) struct LookalikeRereadTests {
    let folder = temporaryFolder()
    let items = ["AXE", "MACE", "CAPE", "WHIP", "SPEAR"]
    var deckFolder: URL { folder.appending(path: "Pathfinder Weapons & Armor Deck/Download") }
    var otherDeckFolder: URL { folder.appending(path: "Pathfinder Gear Deck/Download") }

    func library() throws -> SharedLibrary {
        try SharedLibrary(folder: folder.appending(path: "Tableside"), app: .pawnShop)
    }

    @Test func aDeckReadAgainKeepsNotesAndCreatureLinksUnderTheCorrectedNames() throws {
        try writeImageDeck(items, in: deckFolder)
        let library = try library()
        try library.add(deckFolder, keeping: false)
        let database = try library.connection()
        let read = try library.artEntries().sorted { $0.name < $1.name }
        try #require(read.count == items.count, "the first read came back short")
        for entry in read { try misname(entry.id, in: database) }
        try library.setNote(ArtNote(tags: ["blade"]), forArt: read[0].id)
        try library.setCreatureArt(.library(read[1].id), for: "bandit")
        try markReadBeforeTheFix(database)

        try library.add(deckFolder, keeping: false)

        let entries = try library.artEntries()
        #expect(entries.count == items.count)
        #expect(Set(entries.map(\.name)) == ["Axe", "Mace", "Cape", "Whip", "Spear"])
        #expect(Set(entries.map(\.id)) == Set(read.map(\.id)), "reading again keeps each item's ID")
        let tagged = try #require(try library.artEntry(id: read[0].id))
        #expect(try library.notes()[tagged.id]?.tags == ["blade"])
        let linked = try #require(try library.artEntry(id: read[1].id))
        #expect(try library.creatureArt() == ["bandit": .library(linked.id)])
    }

    /// A build with an older reader leaves a deck a newer one has read as it is, so two kits sharing a library don't
    /// read it back and forth: here this build plays the older one.
    @Test func aDeckReadByANewerReaderIsNotReadAgain() throws {
        try writeImageDeck(items, in: deckFolder)
        let library = try library()
        try library.add(deckFolder, keeping: false)
        let database = try library.connection()
        let read = try library.artEntries()
        try #require(read.count == items.count, "the first read came back short")
        try misname(read[0].id, in: database)
        try database.run("UPDATE sources SET readerVersion = ?", [.integer(Int64(PawnExtractor.imageDeckVersion + 1))])

        let report = try library.add(deckFolder, keeping: false)

        #expect(report.wasImported, "known already: only this app's access is recorded")
        #expect(try library.artEntry(id: read[0].id)?.name != read[0].name)
        #expect(try library.sources().first?.readerVersion == PawnExtractor.imageDeckVersion + 1)
    }

    /// An image deck's item has no thumbnail, so it joins other art by name only with the same back file, and so
    /// the same key. The same picture in other bytes stays apart: a corrected name never moves an item onto another
    /// deck's art, and its note stays where it was.
    @Test func aCorrectedNameDoesNotJoinAnotherDecksArt() throws {
        try writeImageDeck(items, in: deckFolder)
        try writeImageDeck(["AXE", "LANCE", "GLAIVE", "FLAIL", "SICKLE"], in: otherDeckFolder)
        try sameAxeInOtherBytes()
        let library = try library()
        try library.add(otherDeckFolder, keeping: false)
        try library.add(deckFolder, keeping: false)
        let axes = try library.artEntries().filter { $0.name == "Axe" }
        try #require(axes.count == 2 && axes.allSatisfy { $0.prints.count == 1 })
        let database = try library.connection()
        let ours = try #require(try axes.first { try isFrom(deckFolder, $0, in: database) })
        try misname(ours.id, in: database)
        try library.setNote(ArtNote(tags: ["blade"]), forArt: ours.id)
        try markReadBeforeTheFix(database)
        let count = try library.artEntries().count

        try library.add(deckFolder, keeping: false)

        let axe = try #require(try library.artEntry(id: ours.id))
        #expect(axe.id == ours.id && axe.name == "Axe" && axe.prints.count == 1)
        #expect(try library.notes()[ours.id]?.tags == ["blade"])
        #expect(try library.artEntries().count == count)
    }

    // MARK: Helpers

    /// Names art `id` as macOS 27.3 read it: its Latin letters in Cyrillic lookalikes.
    private func misname(_ id: UUID, in database: SQLiteDatabase) throws {
        let row = try #require(try database.rows("SELECT name FROM art WHERE id = ?", [.text(id.uuidString)]).first)
        let name = String(try #require(row.text("name")).map { Self.cyrillic[$0] ?? $0 })
        try database.run("UPDATE art SET name = ?, foldedName = ? WHERE id = ?",
                         [.text(name), .text(ArtKey.foldedName(name)), .text(id.uuidString)])
    }

    private func isFrom(_ deckFolder: URL, _ entry: SharedArtEntry, in database: SQLiteDatabase) throws -> Bool {
        let sourceID = try ArtLibrary.digest(of: ArtLibrary.libraryFile(for: deckFolder))
        return !(try database.rows("SELECT 1 FROM prints WHERE entry = ? AND source = ?",
                                   [.text(entry.id.uuidString), .text(sourceID)]).isEmpty)
    }

    /// Makes the other deck's axe the same picture as this deck's in other bytes, as two decks printing one item
    /// have: a byte after the JPEG's end changes the back file's digest, and so the key, but not the thumbnail.
    private func sameAxeInOtherBytes() throws {
        let back = otherDeckFolder.appendingPathComponent("Deck Backs1.jpg")
        var bytes = try Data(contentsOf: back)
        bytes.append(0)
        try bytes.write(to: back)
    }

    private func markReadBeforeTheFix(_ database: SQLiteDatabase) throws {
        try database.run("UPDATE sources SET readerVersion = ?", [.integer(Int64(PawnExtractor.imageDeckVersion - 1))])
    }

    private static let cyrillic: [Character: Character] = [
        "A": "\u{0410}", "C": "\u{0421}", "E": "\u{0415}", "M": "\u{041C}", "P": "\u{0420}", "X": "\u{0425}",
        "a": "\u{0430}", "c": "\u{0441}", "e": "\u{0435}", "p": "\u{0440}", "x": "\u{0445}"
    ]
}
