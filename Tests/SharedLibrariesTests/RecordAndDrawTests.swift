import ArtExtraction
import ArtExtractionTestSupport
import CoreGraphics
import Foundation
@testable import SharedLibraries
import Testing

/// `commit` in its two halves: recording a PDF's art, and drawing its pictures, by another connection if need be.
@Suite struct RecordAndDrawTests {
    let folder = temporaryFolder()

    func library(in name: String = "Tableside", app: TablesideApp = .pawnShop) throws -> SharedLibrary {
        try SharedLibrary(folder: folder.appending(path: name), app: app)
    }

    func prepared() throws -> PreparedArt {
        let pawns = ["GOBLIN WARRIOR", "OGRE"].enumerated().map { index, name in
            DrawnPawn(rect: CGRect(x: 20 + 100 * index, y: 600, width: 81, height: 138),
                      art: creatureArt(variant: index), name: name)
        }
        return try ArtLibrary.prepare(try writePawnPDF(pawns, named: "Pathfinder Test Pawn Box PDF.pdf", in: folder))
    }

    func pictureFiles(of library: SharedLibrary) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: library.picturesFolder.path).sorted()
    }

    @Test func recordsTheArtAndLeavesItsPicturesToAnotherConnection() throws {
        let main = try library()
        let recorded = try main.record(prepared(), location: .kept)
        #expect(recorded.report.added == 2 && recorded.pictures.count == 2)
        #expect(try main.artEntries().allSatisfy { $0.picture == nil })
        #expect(try pictureFiles(of: main).isEmpty)

        let counter = try main.changeCounter()
        try library().draw(recorded.pictures)
        let entries = try main.artEntries(changedSince: counter)
        #expect(entries.count == 2 && entries.allSatisfy { $0.picture == "\($0.id.uuidString).heic" })
        #expect(try pictureFiles(of: main) == entries.compactMap(\.picture).sorted())
    }

    @Test func givesTheSameLibraryAsCommit() throws {
        let art = try prepared()
        let whole = try library(in: "Whole"), halves = try library(in: "Halves")
        let report = try whole.commit(art, location: .kept)
        let recorded = try halves.record(art, location: .kept)
        try halves.draw(recorded.pictures)

        #expect(recorded.report == report)
        #expect(try halves.artEntries() == whole.artEntries() && halves.changeCounter() == whole.changeCounter())
        #expect(try pictureFiles(of: halves) == pictureFiles(of: whole))
    }

    @Test func leavesAWholeLibraryWhenItsPicturesAreNeverDrawn() throws {
        let library = try library()
        _ = try library.record(prepared(), location: .kept)
        for entry in try library.artEntries() {
            #expect(library.isAvailable(entry) && library.picture(of: entry, maxPixels: 64) != nil)
            #expect(try library.artEntry(id: entry.id)?.picture == "\(entry.id.uuidString).heic")
        }
    }

    @Test func releasesItsClaimOnceTheArtIsRecorded() throws {
        let art = try prepared()
        _ = try library().record(art, location: .kept)
        #expect(try library(app: .fieldGuide).claim(sourceID: art.digest))
    }

    @Test func hasNothingToDrawForAPDFReadBefore() throws {
        let art = try prepared(), library = try library()
        try library.commit(art, location: .kept)
        let again = try library.record(art, location: .kept)
        #expect(again.report.wasImported && again.pictures.isEmpty)
        try library.draw(again.pictures)
        #expect(library.isOpen, "nothing to draw, nothing to close")
    }

    /// With no folder to save into, every picture fails and nothing is named, so the database stays as the drawing
    /// had it: closed.
    @Test func holdsNoConnectionWhileItDraws() throws {
        let library = try library()
        let recorded = try library.record(prepared(), location: .kept)
        try FileManager.default.removeItem(at: library.picturesFolder)
        #expect(library.isOpen)
        #expect(throws: SharedLibraryError.self) { try library.draw(recorded.pictures) }
        #expect(!library.isOpen)
        #expect(try library.artEntries().count == 2)
    }

    @Test func holdsNoConnectionWhileSyncingDraws() throws {
        let library = try library()
        _ = try library.record(prepared(), location: .kept)
        try FileManager.default.removeItem(at: library.picturesFolder)
        #expect(throws: SharedLibraryError.self) { try library.drawMissingPictures(limit: 10) }
        #expect(!library.isOpen)
    }

    @Test func deletesThePicturesOfAPDFAnotherAppRemovedMeanwhile() throws {
        let main = try library(), art = try prepared()
        let recorded = try main.record(art, location: .kept)
        try library(app: .turnkeeper).remove(sourceID: art.digest)
        // The PDF itself is still where the user has it, so the pictures can be drawn.
        try main.draw(recorded.pictures)
        #expect(try main.artEntries().isEmpty && pictureFiles(of: main).isEmpty)
    }
}
