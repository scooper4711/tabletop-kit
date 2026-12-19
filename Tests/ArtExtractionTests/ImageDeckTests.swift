import CoreGraphics
import Foundation
import Testing
@testable import ArtExtraction
import ArtExtractionTestSupport

// Serialized: reading a picture holds a concurrency thread for the whole Vision call (see TextRecognitionProbe).
@Suite(.serialized) struct ImageDeckTests {
    let folder = temporaryFolder()
    let fiveItems = ["DAGGER", "LONGSWORD", "FULL PLATE", "WHIP", "SPEAR"]
    var deckFolder: URL {
        folder.appendingPathComponent("Pathfinder Weapons & Armor Deck/Pathfinder Weapons & Armor Deck (Download)")
    }

    @Test func recognizesAFolderOfCardPicturesInAnItemDeck() throws {
        try writeImageDeck(fiveItems, in: deckFolder)
        let deck = try #require(ImageDeck.containing(deckFolder))
        #expect(deck.cards.map(\.number) == [1, 2, 3, 4, 5] && deck.cards.allSatisfy { $0.front != nil })
        #expect(deck.title == "Pathfinder Weapons & Armor Deck")
        #expect(ImageDeck.containing(deckFolder.appendingPathComponent("Deck Backs2.jpg")) == deck)
        #expect(ProductScanner.artPDFs(in: folder).map { $0.resolvingSymlinksInPath().path }
                == [deckFolder.resolvingSymlinksInPath().path])
        let other = folder.appendingPathComponent("Pathfinder Condition Card Deck")
        try writeImageDeck(["FRIGHTENED", "SICKENED", "PRONE"], in: other)
        #expect(ImageDeck.containing(other) == nil)
    }

    @Test(.enabled(if: textRecognitionWorks, "text recognition doesn't work on this machine"))
    func cutsEachItemFromTheSharedBackgroundAndReadsItsName() throws {
        try writeImageDeck(fiveItems, in: deckFolder)
        let result = try PawnExtractor.extract(from: deckFolder)
        #expect(result.pawns.map(\.name) == ["Dagger", "Longsword", "Full Plate", "Whip", "Spear"])
        let first = try #require(result.pawns.first)
        guard case .drawnItem(let png) = first.shape else { Issue.record("expected a drawn item"); return }
        let picture = try #require(image(fromPNG: png))
        // The shape alone, cropped to it: 60 × 84 pixels of the 300 × 420 card, opaque.
        #expect(abs(picture.width - 60) <= 2 && abs(picture.height - 84) <= 2)
        #expect(pixel(of: picture, x: 30, y: 42)[3] == 255)
    }

    @Test func digestsEachBackFileAsStored() throws {
        try writeImageDeck(fiveItems, in: deckFolder)
        let deck = try #require(ImageDeck.containing(deckFolder))
        let result = ImageDeckExtractor.extract(from: deck)
        let files = try deck.cards.map { ContentDigest.hex(of: try Data(contentsOf: $0.back)) }
        #expect(result.pawns.map(\.fingerprint.imageDigests) == files.map { [$0] })
    }

    @Test func readsImageDecksWithTheirOwnVersion() throws {
        try writeImageDeck(fiveItems, in: deckFolder)
        #expect(PawnExtractor.version(of: deckFolder) == PawnExtractor.imageDeckVersion)
        #expect(PawnExtractor.version(of: deckFolder.appendingPathComponent("Deck Backs1.jpg")) == 8)
        #expect(PawnExtractor.version(of: folder.appendingPathComponent("Pawn Box.pdf")) == PawnExtractor.version)
        #expect(PawnExtractor.imageDeckVersion >= PawnExtractor.version)
        let library = try ArtLibrary(folder: folder.appendingPathComponent("Library"))
        try library.add(deckFolder, keeping: false)
        #expect(library.sources.map(\.readerVersion) == [PawnExtractor.imageDeckVersion])
        #expect(try library.add(deckFolder, keeping: false).wasImported)
        library.sources[0].readerVersion = PawnExtractor.version
        #expect(try !library.add(deckFolder, keeping: false).wasImported)
        #expect(library.entries.count == 5 && library.sources.map(\.readerVersion) == [8])
    }

    @Test func keepsTheItemsInTheLibraryAndKnowsTheFolderAgain() throws {
        try writeImageDeck(fiveItems, in: deckFolder)
        let library = try ArtLibrary(folder: folder.appendingPathComponent("Library"))
        let report = try library.add(deckFolder, keeping: false)
        #expect(report.added == 5 && library.entries.allSatisfy(\.isItem))
        #expect(library.contains(deckFolder.appendingPathComponent("Deck Fronts1.jpg")))
        #expect(library.picture(of: library.entries[0], maxPixels: 50) != nil)
        try FileManager.default.removeItem(at: deckFolder)
        library.refreshStatuses()
        // The items' pictures were kept, so they stay available without the folder.
        #expect(library.entries.allSatisfy(library.isAvailable))
    }

    @Test func readsTheTitleLinesInCapitalsTopToBottom() {
        let lines: [(text: String, box: CGRect)] = [
            ("ACID FLASK", CGRect(x: 0, y: 0.3, width: 1, height: 0.24)),
            ("LESSER", CGRect(x: 0, y: 0.55, width: 1, height: 0.25)),
            ("Though referred to as a flask", CGRect(x: 0, y: 0.05, width: 1, height: 0.17)),
            ("ITEM 1", CGRect(x: 0, y: 0.1, width: 1, height: 0.1))
        ]
        #expect(CardNameReader.name(in: lines) == "Lesser Acid Flask")
        #expect(CardNameReader.name(in: [("BLowgUn", CGRect(x: 0, y: 0, width: 1, height: 0.2))]) == "Blowgun")
        #expect(CardNameReader.name(in: []).isEmpty)
        #expect(CardNameReader.name(onFront: folder.appendingPathComponent("none.jpg")).isEmpty)
    }

    @Test func titlesReadInCyrillicLookalikesComeBackLatin() {
        let backpack = "B\u{0410}\u{0421}\u{041A}P\u{0410}\u{0421}\u{041A}"
        let lines = [("\u{0410}\u{0425}\u{0415}", CGRect(x: 0, y: 0.85, width: 1, height: 0.1)),
                     (backpack, CGRect(x: 0, y: 0.8, width: 1, height: 0.1))]
        #expect(CardNameReader.name(in: lines) == "Axe Backpack")
    }

    /// The titles Maud saw read partly or wholly in Cyrillic on macOS 27.3 (#211), drawn and read again.
    @Test(.enabled(if: textRecognitionWorks, "text recognition doesn't work on this machine"))
    func drawnTitlesAreReadInLatinLetters() throws {
        let titles = ["AXE", "CAPE", "MACE", "BACKPACK", "SCYTHE", "HOOKED KNIFE"]
        try writeImageDeck(titles, in: deckFolder)
        for (index, title) in titles.enumerated() {
            let front = deckFolder.appendingPathComponent("Deck Fronts\(index + 1).jpg")
            let name = CardNameReader.name(onFront: front)
            let isLatin = name.unicodeScalars.allSatisfy { $0.isASCII }
            #expect(isLatin, "\(title) was read as \(name)")
        }
    }

    @Test func textRecognitionWorksOnOurMacs() {
        // The probe must say yes where recognition works, or every test it gates is skipped unseen. This runs on
        // the CI Macs and this Mac, which have a desktop's graphics; GitHub's macOS 27 virtual machines run no kit
        // tests.
        #expect(textRecognitionWorks, "text recognition read nothing: is this a virtual machine?")
    }

    @Test func findsNothingInTooFewOrUnreadablePictures() throws {
        try writeImageDeck(["DAGGER", "LONGSWORD"], in: deckFolder)
        #expect(ImageDeck.containing(deckFolder) == nil)
        try Data("not a picture".utf8).write(to: deckFolder.appendingPathComponent("Deck Backs3.jpg"))
        try Data("not a picture".utf8).write(to: deckFolder.appendingPathComponent("Deck Backs1.jpg"))
        let deck = try #require(ImageDeck.containing(deckFolder))
        #expect(ImageDeckExtractor.extract(from: deck).pawns.isEmpty)
    }
}
