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
        for entry in read { try misname(entry.id, in: database) }
        try library.setNote(ArtNote(tags: ["blade"]), forArt: read[0].id)
        try library.setCreatureArt(.library(read[1].id), for: "bandit")
        try markReadBeforeTheFix(database)

        try library.add(deckFolder, keeping: false)

        let entries = try library.artEntries()
        #expect(entries.count == items.count)
        #expect(Set(entries.map(\.name)) == ["Axe", "Mace", "Cape", "Whip", "Spear"])
        let tagged = try #require(try library.artEntry(id: read[0].id))
        #expect(try library.notes()[tagged.id]?.tags == ["blade"])
        let linked = try #require(try library.artEntry(id: read[1].id))
        #expect(try library.creatureArt() == ["bandit": .library(linked.id)])
    }

    /// The corrected name is one the library already has from another deck, so the item's print joins that art,
    /// and the misnamed art it leaves hands over its note and links before it goes.
    @Test func aCorrectedNameThatJoinsArtFromAnotherDeckKeepsItsNote() throws {
        try writeImageDeck(items, in: deckFolder)
        try writeImageDeck(["AXE", "LANCE", "GLAIVE", "FLAIL", "SICKLE"], in: otherDeckFolder)
        try sameAxeInOtherBytes()
        let library = try library()
        try library.add(otherDeckFolder, keeping: false)
        try library.add(deckFolder, keeping: false)
        let shared = try #require(try library.artEntries().first { $0.name == "Axe" })
        try #require(shared.prints.count == 2, "the two decks' axes should be one piece of art")
        let database = try library.connection()
        let misnamed = try splitOff(shared, readFrom: deckFolder, in: database)
        try library.setNote(ArtNote(tags: ["blade"]), forArt: misnamed)
        try library.setCreatureArt(.library(misnamed), for: "bandit")
        try markReadBeforeTheFix(database)

        try library.add(deckFolder, keeping: false)

        let axe = try #require(try library.artEntry(id: misnamed))
        #expect(axe.id == shared.id && axe.prints.count == 2)
        #expect(try library.notes()[shared.id]?.tags == ["blade"])
        #expect(try library.creatureArt() == ["bandit": .library(shared.id)])
        #expect(try library.artEntries().count == items.count + 4)
    }

    // MARK: Helpers

    /// Names art `id` as macOS 27.3 read it: its Latin letters in Cyrillic lookalikes.
    private func misname(_ id: UUID, in database: SQLiteDatabase) throws {
        let row = try #require(try database.rows("SELECT name FROM art WHERE id = ?", [.text(id.uuidString)]).first)
        let name = String(try #require(row.text("name")).map { Self.cyrillic[$0] ?? $0 })
        try database.run("UPDATE art SET name = ?, foldedName = ? WHERE id = ?",
                         [.text(name), .text(ArtKey.foldedName(name)), .text(id.uuidString)])
    }

    /// Gives the print of `entry` from the deck in `deckFolder` misnamed art of its own, with the print's key as its
    /// ID, as a library holds an item read only there. Returns that art's ID.
    private func splitOff(_ entry: SharedArtEntry, readFrom deckFolder: URL,
                          in database: SQLiteDatabase) throws -> UUID {
        let sourceID = try ArtLibrary.digest(of: ArtLibrary.libraryFile(for: deckFolder))
        let key = try #require(try database.rows("SELECT key FROM prints WHERE entry = ? AND source = ?",
                                                 [.text(entry.id.uuidString), .text(sourceID)]).first?.uuid("key"))
        let columns = try database.rows("PRAGMA table_info(art)").compactMap { $0.text("name") }
        let others = columns.filter { $0 != "id" }.joined(separator: ", ")
        try database.run("INSERT INTO art (id, \(others)) SELECT ?, \(others) FROM art WHERE id = ?",
                         [.text(key.uuidString), .text(entry.id.uuidString)])
        try database.run("UPDATE prints SET entry = ? WHERE key = ?", [.text(key.uuidString), .text(key.uuidString)])
        try misname(key, in: database)
        return key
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
