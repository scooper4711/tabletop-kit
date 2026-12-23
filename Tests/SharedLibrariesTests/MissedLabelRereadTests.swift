import ArtExtraction
import ArtExtractionTestSupport
import CoreGraphics
import Foundation
@testable import SharedLibraries
import Testing

/// A copy of a pawn whose label was missed comes in without a name, and keeps its ID when its PDF is read again and
/// every label is read (#235).
@Suite struct MissedLabelRereadTests {
    let folder = temporaryFolder()

    func pawn(at column: Int, art: Int = 0, name: String = "WARRIOR") -> DrawnPawn {
        DrawnPawn(rect: CGRect(x: 20 + 100 * column, y: 600, width: 81, height: 138), art: artImage(variant: art),
                  name: name)
    }

    /// A library that read `pawns` with an older reader, which missed the labels of those at `missed`.
    func library(printing pawns: [DrawnPawn], missing missed: [Int]) throws -> (library: SharedLibrary, box: URL) {
        let box = try writePawnPDF(pawns, named: "Pathfinder Test Pawn Box PDF.pdf", in: folder)
        let library = try SharedLibrary(folder: folder.appending(path: "Tableside"), app: .pawnShop)
        try library.commit(prepareArt(of: box, missingLabelsIn: missed.map { pawns[$0].rect }), location: .kept)
        try library.connection().run("UPDATE sources SET readerVersion = 0")
        return (library, box)
    }

    func nameless(in library: SharedLibrary) throws -> SharedArtEntry {
        try #require(try library.artEntries().first(where: \.needsName))
    }

    @Test(arguments: [0, 1])
    func aCopyWithoutANameAnswersToTheNamedPawn(missed: Int) throws {
        let (library, box) = try library(printing: [pawn(at: 0), pawn(at: 3)], missing: [missed])
        let twin = try nameless(in: library)
        let named = try #require(try library.artEntries().first { !$0.needsName })
        let oldID = UUID()
        try library.write { writer in try writer.addAlias(oldID, app: .turnkeeper, entry: twin.id) }
        try library.setNote(ArtNote(tags: ["club"]), forArt: twin.id)
        try library.setCreatureArt(.library(twin.id), for: "bandit")

        try library.add(box, keeping: true)

        let warrior = try #require(try library.artEntries().first)
        #expect(try library.artEntries().count == 1)
        #expect(warrior.id == named.id && warrior.name == "Warrior" && warrior.prints.map(\.print.copies) == [2])
        #expect(try library.artEntry(id: twin.id)?.id == named.id)
        #expect(try library.artEntry(id: oldID)?.id == named.id)
        #expect(try library.notes()[named.id]?.tags == ["club"])
        #expect(try library.creatureArt() == ["bandit": .library(named.id)])
    }

    @Test func aCopyOfOnePictureUnderTwoNamesIsLeftUnpaired() throws {
        let printed = [pawn(at: 0), pawn(at: 1, name: "CAPTAIN"), pawn(at: 3)]
        let (library, box) = try library(printing: printed, missing: [2])
        let twin = try nameless(in: library)

        try library.add(box, keeping: true)

        #expect(try library.artEntries().map(\.name).sorted() == ["Captain", "Warrior"])
        #expect(try library.artEntry(id: twin.id) == nil)
    }

    @Test func aPawnNoLongerFoundIsNotPairedWithOtherArtOrAnotherSize() throws {
        let gone = pawn(at: 3)
        let (library, box) = try library(printing: [pawn(at: 0, art: 1, name: "OGRE"), gone], missing: [1])
        let twin = try nameless(in: library)
        var large = gone
        large.rect = CGRect(x: 20, y: 300, width: 138, height: 180)
        let other = try writePawnPDF([pawn(at: 0, art: 1, name: "OGRE"), large], named: "Other PDF.pdf", in: folder)
        let source = try #require(try library.sources().first)
        let reading = PreparedArt(file: box, title: source.title, digest: source.id, byteCount: source.byteCount,
                                  extraction: try ArtLibrary.prepare(other).extraction)

        try library.commit(reading, location: .kept)

        #expect(try library.artEntries().map(\.name).sorted() == ["Ogre", "Warrior"])
        #expect(try library.artEntry(id: twin.id) == nil)
    }

    @Test(arguments: [nil, "Karl"] as [String?])
    func theNameTheUserGaveACopyWithoutANameStays(namedPawnsUserName: String?) throws {
        let (library, box) = try library(printing: [pawn(at: 0), pawn(at: 3)], missing: [1])
        let twin = try nameless(in: library)
        let named = try #require(try library.artEntries().first { !$0.needsName })
        try library.setNote(ArtNote(userName: "Masked Duelist"), forArt: twin.id)
        try library.setNote(ArtNote(userName: namedPawnsUserName, tags: ["sword"]), forArt: named.id)

        try library.add(box, keeping: true)

        #expect(try library.notes()[named.id]?.userName == "Masked Duelist")
    }

    @Test func automaticTagsOfACopyDontReplaceTheNameTheUserGaveTheNamedPawn() throws {
        let (library, box) = try library(printing: [pawn(at: 0), pawn(at: 3)], missing: [1])
        let twin = try nameless(in: library)
        let named = try #require(try library.artEntries().first { !$0.needsName })
        try library.setNote(ArtNote(userName: "Karl"), forArt: named.id)
        try library.setNote(ArtNote(tags: ["club"], tagModel: "model"), forArt: twin.id)

        try library.add(box, keeping: true)

        #expect(try library.notes() == [named.id: ArtNote(userName: "Karl", tags: ["club"], tagModel: "model")])
    }

    /// Art without images is keyed by its place, so a copy keeps its own ID and is never paired.
    @Test func aCopyWithoutImagesKeepsAnIDOfItsOwn() throws {
        let printed = [0, 3].map { DrawnPawn(rect: pawn(at: $0).rect, name: "WARRIOR") }
        let (library, box) = try library(printing: printed, missing: [1])
        let twin = try nameless(in: library)
        try #require(twin.fingerprint.imageDigests.isEmpty)

        try library.add(box, keeping: true)

        #expect(try library.artEntries().map(\.name) == ["Warrior", "Warrior"])
        #expect(try library.artEntry(id: twin.id)?.id == twin.id)
    }

    @Test func aPawnThatHasANameIsNotPairedWithItsCopy() throws {
        let (library, box) = try library(printing: [pawn(at: 0), pawn(at: 3)], missing: [1])
        let twin = try nameless(in: library)
        try library.connection().run("UPDATE art SET name = 'Captain', needsName = 0 WHERE id = ?",
                                     [.text(twin.id.uuidString)])

        try library.add(box, keeping: true)

        #expect(try library.artEntry(id: twin.id) == nil)
    }

    @Test func missingALabelWhereNoPawnIsPrintedThrows() throws {
        let box = try writePawnPDF([pawn(at: 0)], named: "Pathfinder Test Pawn Box PDF.pdf", in: folder)
        let place = CGRect(x: 400, y: 100, width: 81, height: 138)
        #expect(throws: NoLabelMissedError.self) {
            try prepareArt(of: box, missingLabelsIn: [place])
        }
    }
}

/// The same on a device that gets the new reading from another one.
@Suite struct SyncMissedLabelTests {
    @Test func aCopyWithoutANameKeepsItsIDOnBothDevices() throws {
        let devices = try SyncedDevices()
        let first = DrawnPawn(rect: CGRect(x: 20, y: 600, width: 81, height: 138), art: artImage(variant: 0),
                              name: "WARRIOR")
        var second = first
        second.rect.origin.x = 300
        let box = try devices.first.pawnBox([first, second])
        for library in [devices.firstLibrary, devices.secondLibrary] {
            try library.commit(prepareArt(of: box, missingLabelsIn: [second.rect]), location: .kept)
            try library.connection().run("UPDATE sources SET readerVersion = 0")
        }
        let twin = try #require(try devices.secondLibrary.artEntries().first(where: \.needsName))
        try devices.firstLibrary.add(box, keeping: true)

        try devices.exchange()

        for library in [devices.firstLibrary, devices.secondLibrary] {
            #expect(try library.artEntries().map(\.name) == ["Warrior"])
            #expect(try library.artEntry(id: twin.id)?.name == "Warrior")
        }
    }
}
