@testable import ArtExtraction
import ArtExtractionTestSupport
import CoreGraphics
import Foundation
@testable import SharedLibraries
import Testing

/// An image deck read again when some of its cards' names can't be read this time: those cards keep the art, name and
/// note the older reading gave them (scooper4711/pawn-shop#184). The readings are made without text recognition.
@Suite struct UnreadNameRereadTests {
    let folder = temporaryFolder()
    let names = ["Axe", "Mace", "Cape"]
    var deckFolder: URL { folder.appending(path: "Pathfinder Weapons & Armor Deck/Download") }

    @Test func aCardWhoseNameFailsKeepsItsArtAndNote() throws {
        let library = try libraryHavingRead(names)
        let mace = try art(named: "Mace", in: library)
        let oldID = UUID()
        try library.write { writer in try writer.addAlias(oldID, app: .turnkeeper, entry: mace.id) }
        try library.setNote(ArtNote(tags: ["blunt"]), forArt: mace.id)
        try library.setCreatureArt(.library(mace.id), for: "bandit")

        let report = try read(["Axe", "", "Cape"], into: library)

        #expect(report.unnamed == 0 && report.added + report.alreadyKnown == 3)
        #expect(try library.artEntries().map(\.name).sorted() == names.sorted())
        let kept = try art(named: "Mace", in: library)
        #expect(kept.id == mace.id && !kept.needsName && kept.prints.count == 1 && kept.picture == mace.picture)
        #expect(try library.artEntry(id: oldID)?.id == mace.id)
        #expect(try library.notes()[mace.id]?.tags == ["blunt"])
        #expect(try library.creatureArt() == ["bandit": .library(mace.id)])
        let picture = try #require(kept.picture)
        #expect(FileManager.default.fileExists(atPath: library.pictureFile(picture).path))
        #expect(try library.sources().first?.readerVersion == PawnExtractor.imageDeckVersion, "not read again")
    }

    @Test func theKeptArtHasTheNewReadingsPrint() throws {
        let library = try libraryHavingRead(names)
        let before = try art(named: "Mace", in: library).prints[0].print.face

        try read(["Axe", "", "Cape"], into: library, left: 21)

        let faces = try art(named: "Mace", in: library).prints.map(\.print.face)
        #expect(faces.map(\.rect.minX) == [21] && before.rect.minX == 20)
    }

    @Test func aCardNeverNamedStaysOutAndIsCounted() throws {
        let library = try libraryHavingRead(["Axe", "", "Cape"])

        let report = try read(["Axe", "", "Cape"], into: library)

        #expect(report.unnamed == 1)
        #expect(try library.artEntries().map(\.name).sorted() == ["Axe", "Cape"])
    }

    /// A card moved in from an app's own library has a key made with its name, and no place (page 0).
    @Test func aCardMovedInKeepsItsArtToo() throws {
        let library = try libraryHavingRead(names)
        let mace = try art(named: "Mace", in: library)
        let oldKey = UUID()
        try moveIn(mace, key: oldKey, library: library)
        try library.setNote(ArtNote(tags: ["blunt"]), forArt: mace.id)

        try read(["Axe", "", "Cape"], into: library)

        let kept = try art(named: "Mace", in: library)
        #expect(kept.id == mace.id && kept.prints.count == 1 && kept.prints[0].key != oldKey)
        #expect(try library.artEntry(id: oldKey)?.id == mace.id)
        #expect(try library.notes()[mace.id]?.tags == ["blunt"])
    }

    // MARK: Helpers

    /// A library that read the deck with an older reader, which gave the cards `names`.
    private func libraryHavingRead(_ names: [String]) throws -> SharedLibrary {
        try writeImageDeck(names, in: deckFolder)
        let library = try SharedLibrary(folder: folder.appending(path: "Tableside"), app: .pawnShop)
        try read(names, into: library)
        try library.connection().run("UPDATE sources SET readerVersion = ?",
                                     [.integer(Int64(PawnExtractor.imageDeckVersion - 1))])
        return library
    }

    /// Adds the deck as read with these names, "" for one that can't be read, whatever text recognition does here.
    @discardableResult
    private func read(_ names: [String], into library: SharedLibrary, left: CGFloat = 20) throws -> ArtImportReport {
        let cards = try names.enumerated().map { index, name in
            let back = try Data(contentsOf: deckFolder.appending(path: "Deck Backs\(index + 1).jpg"))
            let face = PawnFace(pageIndex: index + 1, rect: CGRect(x: left, y: 40, width: 60, height: 84), rotation: 0)
            return ExtractedPawn(name: name, size: .medium, front: face, back: face.mirroredCopy(),
                                 fingerprint: ArtFingerprint(imageDigests: [ContentDigest.hex(of: back)]), copies: 1,
                                 shape: .drawnItem(Data("picture".utf8)))
        }
        let reading = PreparedArt(file: deckFolder, title: "Pathfinder Weapons & Armor Deck",
                                  digest: try ArtLibrary.digest(of: deckFolder), byteCount: 1,
                                  extraction: ExtractionResult(pawns: cards))
        return try library.commit(reading, location: .referenced(FileReference(deckFolder)))
    }

    private func art(named name: String, in library: SharedLibrary) throws -> SharedArtEntry {
        try #require(try library.artEntries().first { $0.name == name })
    }

    private func moveIn(_ entry: SharedArtEntry, key: UUID, library: SharedLibrary) throws {
        var face = entry.prints[0].print.face
        face.pageIndex = 0
        try library.connection().run("UPDATE prints SET key = ?, front = ? WHERE entry = ?",
                                     [.text(key.uuidString), .blob(try JSONEncoder().encode(face)),
                                      .text(entry.id.uuidString)])
    }
}
