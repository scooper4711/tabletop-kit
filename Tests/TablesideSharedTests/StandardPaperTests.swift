import CoreGraphics
import TablesideShared
import Testing

@Suite struct StandardPaperTests {
    /// Apps store these: Mapsmith keeps the chosen paper by its raw value. A renamed case would lose the user's
    /// choice without an error, so these strings never change.
    @Test func theStoredNamesNeverChange() {
        #expect(StandardPaper.allCases.map(\.rawValue) == ["letter", "legal", "a4", "a3", "tabloid"])
    }

    /// Maps and pawns are printed at true size on these, so the sizes are written out here too.
    @Test func everyPaperHasItsExactSize() {
        let sizes: [StandardPaper: CGSize] = [
            .letter: CGSize(width: 612, height: 792), .legal: CGSize(width: 612, height: 1008),
            .a4: CGSize(width: 595.28, height: 841.89), .a3: CGSize(width: 841.89, height: 1190.55),
            .tabloid: CGSize(width: 792, height: 1224)
        ]
        for paper in StandardPaper.allCases {
            #expect(paper.size == sizes[paper])
            #expect(paper.id == paper.rawValue)
        }
    }

    @Test func everyPaperHasATitle() {
        #expect(StandardPaper.allCases.map(\.title) == ["US Letter", "US Legal", "A4", "A3", "Tabloid"])
    }

    @Test func theMarginIsLeftBlankOnEverySide() {
        #expect(StandardPaper.letter.printableRect() == CGRect(x: 18, y: 18, width: 576, height: 756))
        #expect(StandardPaper.letter.printableRect(marginInches: 1) == CGRect(x: 72, y: 72, width: 468, height: 648))
        #expect(StandardPaper.a3.printableRect(marginInches: 0) == CGRect(origin: .zero, size: StandardPaper.a3.size))
    }

    @Test func aSizeMatchesItsPaperToWithinAPoint() {
        for paper in StandardPaper.allCases { #expect(StandardPaper(matching: paper.size) == paper) }
        #expect(StandardPaper(matching: CGSize(width: 595, height: 842)) == .a4)
        #expect(StandardPaper(matching: CGSize(width: 613, height: 792)) == nil)
        #expect(StandardPaper(matching: CGSize(width: 612, height: 793)) == nil)
    }

    @Test func aLandscapeSizeMatchesNoPaper() {
        #expect(StandardPaper(matching: CGSize(width: 792, height: 612)) == nil)
    }

    @Test func picksLetterOrA4ByRegion() {
        #expect(StandardPaper.regionalDefault(regionCode: "US") == .letter)
        #expect(StandardPaper.regionalDefault(regionCode: "CA") == .letter)
        #expect(StandardPaper.regionalDefault(regionCode: "DE") == .a4)
        #expect(StandardPaper.regionalDefault(regionCode: nil) == .a4)
    }
}
