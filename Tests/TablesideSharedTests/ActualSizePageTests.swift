import CoreGraphics
import Foundation
import Testing
@testable import TablesideShared

/// The printed scale of Mapsmith's maps and Pawn Shop's pawns: an inch in the PDF is an inch on the paper.
@Suite struct ActualSizePageTests {
    /// A one-inch square, an inch from the left and two inches from the top of a page.
    private static let inch = CGRect(x: 72, y: 144, width: 72, height: 72)

    @Test func anInchStaysAnInchAtThePapersTopLeft() throws {
        let page = try makePage(mediaBox: CGRect(x: 0, y: 0, width: 612, height: 792))
        #expect(try inkedArea(of: page, on: CGSize(width: 612, height: 792)) == Self.inch)
    }

    @Test func aPageOnLargerPaperIsNeitherEnlargedNorCentered() throws {
        let page = try makePage(mediaBox: CGRect(x: 0, y: 0, width: 300, height: 400))
        #expect(try inkedArea(of: page, on: CGSize(width: 612, height: 792)) == Self.inch)
    }

    @Test func aPageOnSmallerPaperIsNotShrunk() throws {
        let page = try makePage(mediaBox: CGRect(x: 0, y: 0, width: 842, height: 1191))
        #expect(try inkedArea(of: page, on: CGSize(width: 595, height: 842)) == Self.inch)
    }

    @Test func theMediaBoxDecidesWhereThePageStarts() throws {
        let page = try makePage(mediaBox: CGRect(x: 30, y: -50, width: 612, height: 792))
        #expect(try inkedArea(of: page, on: CGSize(width: 612, height: 792)) == Self.inch)
    }

    @Test func thePageFollowsThePapersOrigin() throws {
        let page = try makePage(mediaBox: CGRect(x: 0, y: 0, width: 300, height: 400))
        let area = try inkedArea(of: page, on: CGSize(width: 612, height: 792), origin: CGPoint(x: 10, y: 20))
        #expect(area == Self.inch.offsetBy(dx: 10, dy: 20))
    }

    @Test func theContextIsLeftAsItWas() throws {
        let page = try makePage(mediaBox: CGRect(x: 0, y: 0, width: 300, height: 400))
        let context = try makePaper(CGSize(width: 300, height: 400))
        let before = context.ctm
        ActualSizePage.draw(page, in: context, paper: CGRect(x: 0, y: 0, width: 300, height: 400))
        #expect(context.ctm == before)
    }

    @Test func onlyPaperWiderThanHighIsLandscape() {
        #expect(ActualSizePage.isLandscape(CGSize(width: 842, height: 595)))
        #expect(!ActualSizePage.isLandscape(CGSize(width: 500, height: 500)))
        #expect(StandardPaper.allCases.allSatisfy { !ActualSizePage.isLandscape($0.size) })
    }

    @Test func thePrinterIsAskedForUprightPaper() {
        for paper in StandardPaper.allCases {
            let turned = CGSize(width: paper.size.height, height: paper.size.width)
            #expect(ActualSizePage.uprightSize(paper.size) == paper.size)
            #expect(ActualSizePage.uprightSize(turned) == paper.size)
        }
    }

    @Test func aPDFIsReadWithAllItsPages() throws {
        let data = try makePDF(mediaBox: CGRect(x: 0, y: 0, width: 300, height: 400))
        #expect(try ActualSizePage.document(in: data, title: "Map").numberOfPages == 1)
    }

    @Test(arguments: [Data(), Data("not a PDF".utf8)]) func whatIsNoPDFSaysWhichJobFailed(data: Data) {
        let error = ActualSizePrintError.unreadablePDF(title: "Map")
        #expect(throws: error) { try ActualSizePage.document(in: data, title: "Map") }
        #expect(error.localizedDescription == "Printing “Map” failed: its PDF can't be read.")
    }

    private func makePage(mediaBox: CGRect) throws -> CGPDFPage {
        try #require(ActualSizePage.document(in: makePDF(mediaBox: mediaBox), title: "Test").page(at: 1))
    }

    /// One page with a black square at `inch`, measured from the top left of its media box.
    private func makePDF(mediaBox: CGRect) throws -> Data {
        let data = NSMutableData()
        var box = mediaBox
        let consumer = try #require(CGDataConsumer(data: data as CFMutableData))
        let context = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
        context.beginPDFPage(nil)
        context.fill(CGRect(x: box.minX + Self.inch.minX, y: box.maxY - Self.inch.maxY,
                            width: Self.inch.width, height: Self.inch.height))
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    /// White paper, one pixel to the point, with its origin at the top left as in a UIKit print job.
    private func makePaper(_ size: CGSize) throws -> CGContext {
        let context = try #require(CGContext(data: nil, width: Int(size.width), height: Int(size.height),
                                             bitsPerComponent: 8, bytesPerRow: Int(size.width),
                                             space: CGColorSpaceCreateDeviceGray(),
                                             bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(origin: .zero, size: size))
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        return context
    }

    /// Where the ink is on the paper, from its top left corner.
    private func inkedArea(of page: CGPDFPage, on size: CGSize, origin: CGPoint = .zero) throws -> CGRect {
        let context = try makePaper(size)
        ActualSizePage.draw(page, in: context, paper: CGRect(origin: origin, size: size))
        let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        var area = CGRect.null
        for row in 0..<context.height {
            for column in 0..<context.width where pixels[row * context.bytesPerRow + column] < 128 {
                area = area.union(CGRect(x: column, y: row, width: 1, height: 1))
            }
        }
        return area
    }
}
