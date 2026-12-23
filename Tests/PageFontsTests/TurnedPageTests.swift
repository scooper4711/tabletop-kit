import CoreGraphics
import Foundation
@testable import PageFonts
import PDFKit
import Testing

/// Pages stored turned: `/Rotate` says how far a viewer turns them clockwise to show them upright.
extension PageFontReaderTests {
    /// A page whose boxes don't start at zero, as in a print PDF with bleed, and how to draw on it so that everything
    /// is upright once the page is turned.
    struct Turn: Sendable {
        let angle: Int
        /// From upright coordinates to the page's own, written out by hand for the crop box below.
        let drawing: String
    }

    static let turns = [
        Turn(angle: 90, drawing: "0 1 -1 0 380 20"), Turn(angle: 180, drawing: "-1 0 0 -1 360 700"),
        Turn(angle: 270, drawing: "0 -1 1 0 -20 680"), Turn(angle: -90, drawing: "0 -1 1 0 -20 680"),
        Turn(angle: 450, drawing: "0 1 -1 0 380 20")
    ]
    /// The crop box is 300 wide and 600 high, from (30, 50).
    private static let boxes = "/MediaBox[20 40 400 700]/CropBox[30 50 330 650]"
    private static let content = """
    BT /F1 9 Tf 40 300 Td (Edicts ) Tj /F2 9 Tf (be kind to others) Tj ET
    0.8 g 40 100 200 80 re f 40 90 m 240 90 l S
    q 50 0 0 40 250 200 cm BI /W 1 /H 1 /BPC 8 /CS /G ID a EI Q
    """

    private static let ordinary = HandwrittenPDF(content: content, layout: boxes)

    private static func turned(_ turn: Turn) -> HandwrittenPDF {
        HandwrittenPDF(content: "q \(turn.drawing) cm\n\(content)\nQ", layout: boxes + "/Rotate \(turn.angle)")
    }

    @Test func aPageThatIsNotTurnedKeepsItsOwnCoordinates() {
        let reader = PageFontReader(Self.ordinary.page)
        #expect(reader.upright == .identity)
        #expect(reader.graphics.fontSpans.map(\.start) == [CGPoint(x: 40, y: 300), CGPoint(x: 71.5, y: 300)])
        #expect(reader.graphics.panels == [CGRect(x: 40, y: 100, width: 200, height: 80)])
        #expect(reader.graphics.rules == [CGRect(x: 39.5, y: 89.5, width: 201, height: 1)])
        #expect(reader.graphics.images == [CGRect(x: 250, y: 200, width: 50, height: 40)])
    }

    @Test(arguments: turns)
    func aTurnedPageReadsAsTheUprightOneDoes(turn: Turn) {
        #expect(PageFontReader(Self.turned(turn).page).graphics == PageFontReader(Self.ordinary.page).graphics)
    }

    /// PDFKit's own transform puts the crop box's corner at zero; the reader's leaves it where the page has it.
    @Test(arguments: turns)
    func uprightTurnsPDFKitsBoxesAsPDFKitShowsThem(turn: Turn) throws {
        let document = Self.turned(turn).document
        defer { withExtendedLifetime(document) {} }
        let page = try #require(document.page(at: 0))
        let upright = PageFontReader(try #require(page.pageRef)).upright
        let box = try #require(page.selection(for: NSRange(location: 0, length: 6))).bounds(for: page)
        let turned = box.applying(upright)
        let shown = box.applying(page.transform(for: .cropBox)).offsetBy(dx: 30, dy: 50)
        #expect(abs(turned.minX - shown.minX) < 0.01 && abs(turned.minY - shown.minY) < 0.01)
        #expect(abs(turned.maxX - shown.maxX) < 0.01 && abs(turned.maxY - shown.maxY) < 0.01)
        #expect(turned.size.width > turned.size.height && abs(turned.minX - 40) < 0.01)
    }

    @Test(arguments: turns)
    func fontsAreFoundAtTheBoxesPDFKitGives(turn: Turn) throws {
        let document = Self.turned(turn).document
        defer { withExtendedLifetime(document) {} }
        let page = try #require(document.page(at: 0))
        let fonts = PageFontReader(try #require(page.pageRef))
        let text = try #require(page.string) as NSString
        let names = (0..<text.length).map { index -> String? in
            let box = page.selection(for: NSRange(location: index, length: 1))?.bounds(for: page) ?? .null
            return fonts.font(at: box)?.fontName
        }
        #expect(names.prefix(6).allSatisfy { $0 == "Madeup-Bold" })
        #expect(names.dropFirst(7).prefix(17).allSatisfy { $0 == "Madeup-Regular" })
    }

    /// A ship's sheet in landscape with `/Rotate 90`: its text is level in the page's own coordinates, and a viewer
    /// shows it sideways. A tab in the margin that the turn does bring level doesn't outweigh the rest.
    @Test(arguments: [90, 180, 270])
    func aPageWhoseTextTheTurnWouldTipOverKeepsItsOwnCoordinates(angle: Int) {
        let content = Self.content + "\nBT /F1 9 Tf 0 1 -1 0 320 100 Tm (Tab) Tj ET"
        let sheet = HandwrittenPDF(content: content, layout: Self.boxes + "/Rotate \(angle)")
        let ordinary = HandwrittenPDF(content: content, layout: Self.boxes)
        let reader = PageFontReader(sheet.page)
        #expect(reader.upright == .identity)
        #expect(reader.graphics == PageFontReader(ordinary.page).graphics)
        #expect(reader.font(at: CGRect(x: 40, y: 298, width: 5, height: 10))?.fontName == "Madeup-Bold")
    }

    @Test func aTurnedPageWithATabThatIsLevelBeforeTheTurnIsStillTurned() {
        let turn = Self.turns[0]
        let content = "q \(turn.drawing) cm\n\(Self.content)\nQ\nBT /F1 9 Tf 40 600 Td (Tab) Tj ET"
        let reader = PageFontReader(HandwrittenPDF(content: content, layout: Self.boxes + "/Rotate 90").page)
        #expect(reader.upright != .identity)
        #expect(reader.graphics.fontSpans.first?.start == CGPoint(x: 40, y: 300))
    }

    /// Without text, or with text that is level neither way, nothing says that the turn is better.
    @Test(arguments: ["0.8 g 40 100 200 80 re f", "BT /F1 9 Tf 0.7 0.7 -0.7 0.7 100 100 Tm (Slanted) Tj ET"])
    func inDoubtATurnedPageKeepsItsOwnCoordinates(content: String) {
        let turned = PageFontReader(HandwrittenPDF(content: content, layout: Self.boxes + "/Rotate 90").page)
        #expect(turned.upright == .identity)
        #expect(turned.graphics == PageFontReader(HandwrittenPDF(content: content, layout: Self.boxes).page).graphics)
    }

    /// Text drawn sideways on an ordinary page, such as a chapter's tab in the margin, stays without a font.
    @Test func sidewaysTextOnAnOrdinaryPageHasNoFont() {
        let pdf = HandwrittenPDF(content: "BT /F1 9 Tf 0 1 -1 0 100 100 Tm (Chapter) Tj ET", layout: Self.boxes)
        let reader = PageFontReader(pdf.page)
        #expect(reader.upright == .identity)
        #expect(reader.font(at: CGRect(x: 92, y: 100, width: 11, height: 5)) == nil)
    }

    @Test(arguments: [0, 360, 45])
    func aTurnThatIsNoneLeavesThePageAsItIs(angle: Int) {
        let pdf = HandwrittenPDF(content: Self.content, layout: Self.boxes + "/Rotate \(angle)")
        #expect(PageFontReader(pdf.page).upright == .identity)
    }
}
