import CoreGraphics
import Foundation
@testable import PageFonts
import PDFKit
import PDFObjects
import Testing

/// One at a time, with the tests of turned pages in `TurnedPageTests.swift`: when about ten tests ask PDFKit for a
/// page's text at the same moment, in fonts the Mac doesn't have, all of them wait forever for the system's font
/// service. A test of this module that asks PDFKit for text belongs in this suite.
@Suite(.serialized) struct PageFontReaderTests {
    private let label = "BT /F1 9 Tf 72 700 Td (Edicts ) Tj /F2 9 Tf (be kind to others) Tj ET"

    /// The font at each character of the page, found as an app does: by the box PDFKit gives the character.
    private func boldText(of pdf: HandwrittenPDF) throws -> String {
        let document = pdf.document
        defer { withExtendedLifetime(document) {} }
        let page = try #require(document.page(at: 0))
        let fonts = PageFontReader(try #require(page.pageRef))
        let text = try #require(page.string) as NSString
        return (0..<text.length).compactMap { index in
            let range = NSRange(location: index, length: 1)
            let box = page.selection(for: range)?.bounds(for: page) ?? .null
            return fonts.font(at: box)?.isBold == true ? text.substring(with: range) : nil
        }.joined().trimmingCharacters(in: .whitespaces)
    }

    @Test func aFontNoDeviceHasIsNamedAndABoldLabelIsToldFromTheTextAfterIt() throws {
        let pdf = HandwrittenPDF(content: label)
        #expect(PageFontReader(pdf.page).graphics.fontSpans.map(\.fontName) == ["Madeup-Bold", "Madeup-Regular"])
        #expect(try boldText(of: pdf) == "Edicts")
    }

    /// Why this module exists; when it fails, PDFKit has learned to read the names itself.
    @Test func pdfKitJoinsTheLabelAndItsTextInAFontOfItsOwn() throws {
        let document = HandwrittenPDF(content: label).document
        defer { withExtendedLifetime(document) {} }
        let page = try #require(document.page(at: 0))
        let text = try #require(page.selection(for: page.bounds(for: .mediaBox))?.attributedString)
        var range = NSRange()
        let font = text.attribute(.font, at: 0, effectiveRange: &range)
        #expect("\(String(describing: font))".contains("Helvetica"))
        #expect(text.attributedSubstring(from: range).string.contains("Edicts be kind"))
    }

    @Test func spansStartAndEndWhereTheirTextDoes() throws {
        let spans = PageFontReader(HandwrittenPDF(content: label).page).graphics.fontSpans
        let (first, second) = (try #require(spans.first), try #require(spans.last))
        #expect(first.start == CGPoint(x: 72, y: 700) && first.size == 9)
        #expect(abs(first.end.x - 103.5) < 0.01 && abs(second.start.x - 103.5) < 0.01)
    }

    @Test(arguments: [
        ("2 Tc (ab) Tj", 14.0), ("3 Tw (a b) Tj", 18.0), ("50 Tz (ab) Tj", 5.0), ("[(a) -1000 (b)] TJ", 20.0)
    ])
    func spacingMovesTheEndOfASpan(commands: String, width: Double) throws {
        let page = HandwrittenPDF(content: "BT /F1 10 Tf 0 700 Td \(commands) ET").page
        #expect(abs(try #require(PageFontReader(page).graphics.fontSpans.first).end.x - width) < 0.01)
    }

    @Test func everyWayToStartALineIsFollowed() {
        let content = """
        BT /F1 10 Tf 1 0 0 1 50 700 Tm (a) Tj 0 -12 TD (b) Tj T* (c) Tj (d) ' 1 2 (e) " 20 TL T* (f) Tj ET
        """
        let starts = PageFontReader(HandwrittenPDF(content: content).page).graphics.fontSpans.map(\.start)
        #expect(starts.map(\.y) == [700, 688, 676, 664, 652, 632] && starts.allSatisfy { $0.x == 50 })
    }

    @Test func textInAFormIsPlacedByTheFormsMatrix() throws {
        let pdf = HandwrittenPDF(content: "q 2 0 0 2 0 0 cm /Fm Do Q BT /F2 9 Tf 10 20 Td (after) Tj ET",
                                 form: "BT /F1 10 Tf 10 50 Td (inside) Tj ET")
        let spans = PageFontReader(pdf.page).graphics.fontSpans
        #expect(spans.map(\.fontName) == ["Madeup-Bold", "Madeup-Regular"])
        #expect(spans.first?.start == CGPoint(x: 220, y: 100) && spans.first?.size == 20)
        #expect(spans.last?.start == CGPoint(x: 10, y: 20))
    }

    @Test func aFontWithTwoByteCodesIsMeasuredByItsWidths() throws {
        let composite = """
        <</Type/Font/Subtype/Type0/BaseFont/Madeup-Black/Encoding/Identity-H/DescendantFonts[<</Type/Font\
        /Subtype/CIDFontType2/BaseFont/Madeup-Black/DW 100/W[1[600 700] 5 6 800]>>]>>
        """.replacingOccurrences(of: "\\\n", with: "")
        let pdf = HandwrittenPDF(content: "BT /F3 10 Tf 0 700 Td <00010002000500060009> Tj ET",
                                 fonts: ["F3": composite])
        let span = try #require(PageFontReader(pdf.page).graphics.fontSpans.first)
        #expect(span.isBold && abs(span.end.x - 30) < 0.01)
    }

    @Test(arguments: [("Helvetica-BoldOblique", 5.56), ("Times-Roman", 4.44), ("Courier", 6.0), ("Madeup", 5.0)])
    func aFontWithoutWidthsIsMeasuredWithoutTheSystemsFonts(name: String, width: Double) throws {
        let pdf = HandwrittenPDF(content: "BT /F3 10 Tf 0 700 Td (a) Tj ET",
                                 fonts: ["F3": HandwrittenPDF.font(name, entries: "")])
        #expect(abs(try #require(PageFontReader(pdf.page).graphics.fontSpans.first).end.x - width) < 0.001)
    }

    /// The standard fonts may come without widths. By one default width, the spans would drift off their letters.
    @Test func aBoldWordAtTheEndOfALineInHelveticaWithoutWidthsIsFound() throws {
        let pdf = HandwrittenPDF(
            content: "BT /F3 10 Tf 72 700 Td (will ill fill till all hills ) Tj /F4 10 Tf (Edicts) Tj ET",
            fonts: ["F3": HandwrittenPDF.font("Helvetica", entries: ""),
                    "F4": HandwrittenPDF.font("Helvetica-Bold", entries: "")])
        #expect(try boldText(of: pdf) == "Edicts")
    }

    @Test func boldAndItalicAreAlsoReadFromTheDescriptor() throws {
        let font = HandwrittenPDF.font("Madeup", entries: "", descriptor: "/Flags 64/FontWeight 700")
        let pdf = HandwrittenPDF(content: "BT /F3 9 Tf 0 700 Td (a) Tj ET", fonts: ["F3": font])
        let span = try #require(PageFontReader(pdf.page).graphics.fontSpans.first)
        #expect(span.isBold && span.isItalic)
    }

    @Test func shapesAndRulesAroundTheTextAreFound() {
        let content = "0.5 g 100 100 200 50 re f 1 g 300 300 90 90 re f 72 600 m 300 600 l S q 40 0 0 30 10 20 cm Q"
        let graphics = PageFontReader(HandwrittenPDF(content: content).page).graphics
        #expect(graphics.panels == [CGRect(x: 100, y: 100, width: 200, height: 50)])
        #expect(graphics.rules.count == 1)
    }

    /// Its box reaches from under the raised letter's own baseline to over the name's.
    @Test func aRaisedLetterBesideABoldNameHasItsOwnFont() throws {
        let fonts = PageFontReader(HandwrittenPDF(content: """
        BT /F1 9 Tf 72 700 Td (Name) Tj ET BT /F2 5 Tf 90 702.5 Td (H) Tj ET
        """).page)
        #expect(fonts.font(at: CGRect(x: 89.6, y: 699, width: 2, height: 6))?.fontName == "Madeup-Regular")
    }

    @Test func aFontsDictionaryCanBeReadByItself() throws {
        let document = HandwrittenPDF(content: label).document
        defer { withExtendedLifetime(document) {} }
        let page = try #require(document.page(at: 0)?.pageRef?.dictionary)
        let fonts = PDFDictionary(ref: page).object("Resources")?.dictionary?.object("Font")?.dictionary
        let metrics = PDFFontMetrics(font: try #require(fonts?.object("F2")?.dictionary).ref)
        #expect(metrics.name == "Madeup-Regular" && !metrics.isBold && !metrics.isItalic)
    }

    // MARK: - What isn't there, and damaged PDFs

    @Test func whereNoHorizontalTextIsDrawnThereIsNoFont() {
        let sideways = "BT /F1 9 Tf 0 1 -1 0 300 300 Tm (sideways) Tj ET"
        let fonts = PageFontReader(HandwrittenPDF(content: label + " " + sideways).page)
        #expect(fonts.graphics.fontSpans.count == 3)
        #expect(fonts.font(at: CGRect(x: 294, y: 310, width: 8, height: 5)) == nil)
        #expect(fonts.font(at: CGRect(x: 72, y: 400, width: 5, height: 9)) == nil)
    }

    @Test(arguments: [CGRect.null, .infinite, CGRect(x: 1e300, y: 0, width: 5, height: 9),
                      CGRect(x: 72, y: CGFloat.nan, width: 5, height: 9),
                      CGRect(x: 0, y: -40_000, width: 9, height: 80_000)])
    func aBoxThatIsNoPlaceOnAPageHasNoFont(box: CGRect) {
        #expect(PageFontReader(HandwrittenPDF(content: label).page).font(at: box) == nil)
    }

    @Test(arguments: ["/FirstChar 9223372036854775807 /Widths [500 500]", "/FirstChar -5 /Widths [500 500]"])
    func aDamagedFirstCharLeavesTheDefaultWidth(entries: String) throws {
        let pdf = HandwrittenPDF(content: "BT /F3 10 Tf 0 700 Td (ab) Tj ET",
                                 fonts: ["F3": HandwrittenPDF.font("Madeup", entries: entries)])
        #expect(try #require(PageFontReader(pdf.page).graphics.fontSpans.first).end.x == 10)
    }

    @Test(arguments: ["9223372036854775807[500 500]", "9223372036854775806 9223372036854775807 500",
                      "1 2147483647 500"])
    func damagedRangesOfACompositeFontAreLeftOutOrCutShort(widths: String) {
        let composite = "<</Type/Font/Subtype/Type0/BaseFont/M/DescendantFonts[<</Type/Font/DW 100/W[\(widths)]>>]>>"
        let pdf = HandwrittenPDF(content: "BT /F3 10 Tf 0 700 Td <0001> Tj ET", fonts: ["F3": composite])
        #expect(PageFontReader(pdf.page).graphics.fontSpans.count == 1)
    }

    @Test func textPlacedFarOffThePageIsNotLookedUp() {
        let content = "BT /F1 9 Tf 1 0 0 1 72 99999999999999999999999 Tm (far) Tj ET " + label
        let fonts = PageFontReader(HandwrittenPDF(content: content).page)
        #expect(fonts.font(at: CGRect(x: 72, y: 698, width: 5, height: 9))?.fontName == "Madeup-Bold")
    }

    @Test func aFormThatDrawsItselfEnds() {
        let pdf = HandwrittenPDF(content: "/Fm Do", form: "BT /F1 9 Tf 0 0 Td (once) Tj ET /Fm Do")
        #expect(!PageFontReader(pdf.page).graphics.fontSpans.isEmpty)
    }
}
