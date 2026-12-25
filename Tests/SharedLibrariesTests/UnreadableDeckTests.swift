import ArtExtraction
import ArtExtractionTestSupport
import Foundation
@testable import SharedLibraries
import Testing

/// An image deck in which no card's name can be read isn't imported, so nothing is lost and a later try works (#168).
/// Serialized: reading a picture holds a concurrency thread for the whole Vision call (see TextRecognitionProbe).
@Suite(.serialized) struct UnreadableDeckTests {
    let folder = temporaryFolder()
    let items = ["AXE", "MACE", "CAPE", "WHIP", "SPEAR"]
    var deckFolder: URL { folder.appending(path: "Pathfinder Weapons & Armor Deck/Download") }

    func library() throws -> SharedLibrary {
        try SharedLibrary(folder: folder.appending(path: "Tableside"), app: .pawnShop)
    }

    @Test func aDeckWithoutReadableNamesIsNotRecordedAsRead() throws {
        try writeImageDeck(items.map { _ in "" }, in: deckFolder)
        let library = try library()

        #expect(throws: PawnExtractionError.namesUnreadable("Pathfinder Weapons & Armor Deck")) {
            try library.add(deckFolder, keeping: false)
        }

        #expect(try library.sources().isEmpty && library.artEntries().isEmpty)
        #expect(!library.contains(deckFolder), "a later try reads it")
    }

    @Test(.enabled(if: textRecognitionWorks, "text recognition doesn't work on this machine"))
    func aSecondReadingWithoutNamesKeepsTheItemsAndTheirNotes() throws {
        try writeImageDeck(items, in: deckFolder)
        let library = try library()
        try library.add(deckFolder, keeping: false)
        let read = try library.artEntries()
        try #require(read.count == items.count, "the first read came back short")
        try library.setNote(ArtNote(tags: ["blade"]), forArt: read[0].id)
        try library.connection().run("UPDATE sources SET readerVersion = ?",
                                     [.integer(Int64(PawnExtractor.imageDeckVersion - 1))])
        for card in 1...items.count { try blankFront(card) }

        #expect(throws: PawnExtractionError.self) { try library.add(deckFolder, keeping: false) }

        #expect(try Set(library.artEntries().map(\.id)) == Set(read.map(\.id)))
        #expect(try library.notes()[read[0].id]?.tags == ["blade"])
        #expect(try library.sources().first?.readerVersion == PawnExtractor.imageDeckVersion - 1, "read again later")
    }

    @Test(.enabled(if: textRecognitionWorks, "text recognition doesn't work on this machine"))
    func aDeckWithOneUnreadableNameIsImported() throws {
        try writeImageDeck(["AXE", "", "CAPE", "WHIP", "SPEAR"], in: deckFolder)
        let library = try library()

        let report = try library.add(deckFolder, keeping: false)

        #expect(report.added == 4 && report.unnamed == 1)
        #expect(try Set(library.artEntries().map(\.name)) == ["Axe", "Cape", "Whip", "Spear"])
    }

    @Test func theMessageSaysWhatToDo() {
        let error: any Error = PawnExtractionError.namesUnreadable("Gear Deck")
        for text in ["\(error)", error.localizedDescription] {
            #expect(text.contains("Gear Deck") && text.contains("Nothing was changed") && text.contains("again"))
        }
        let unreadable: any Error = PawnExtractionError.unreadable("Box.pdf")
        #expect(unreadable.localizedDescription == "\(unreadable)")
    }

    // MARK: Helpers

    /// Takes the name off a card's front and keeps the file's size, since a deck is known by its files' names and
    /// sizes: a deck the library has, on a device that can't read it now.
    private func blankFront(_ card: Int) throws {
        let front = deckFolder.appending(path: "Deck Fronts\(card).jpg")
        let size = try Data(contentsOf: front).count
        let blank = temporaryFolder().appending(path: "Weapons & Armor Deck")
        try writeImageDeck(["", "", ""], in: blank)
        var bytes = try Data(contentsOf: blank.appending(path: "Deck Fronts1.jpg"))
        try #require(bytes.count <= size)
        bytes.append(Data(count: size - bytes.count))
        try bytes.write(to: front)
    }
}
