import ArtExtractionTestSupport
import CoreGraphics
import Foundation
import Testing
@testable import ArtExtraction

/// The one rule for the figure on a face, for a print of the library and for an app's own face (pawn-shop#60).
@Suite("The figure printed on a face")
struct PrintedFigureTests {
    /// The first card's art page: the background, a faded copy and the frame, then the creature as the fourth image.
    private static let creatureIndex = 3

    /// Reads the page, and hands its images over while its PDF is open.
    private func withImages(_ body: ([ImagePlacement]) throws -> Void) throws {
        let file = try writeCardDeck(threeCards, in: temporaryFolder())
        let document = try #require(CGPDFDocument(file as CFURL))
        let page = try #require(document.page(at: 1))
        try withExtendedLifetime(document) { try body(PageScanner.images(on: page)) }
    }

    @Test("With an index, it is that image, cut to the face as it is")
    func byIndex() throws {
        try withImages { images in
            let face = creatureBounds.insetBy(dx: 5, dy: 5)
            let figure = try #require(Figure.printed(in: face, imageIndex: Self.creatureIndex, among: images))
            #expect(figure.bounds == face)
            #expect(figure.placement.rect == images[Self.creatureIndex].rect)
        }
    }

    @Test("Without one, it is the largest image inside the face")
    func largest() throws {
        try withImages { images in
            let page = CGRect(origin: .zero, size: cardPage)
            let figure = try #require(Figure.printed(in: page, imageIndex: nil, among: images))
            let expected = try #require(Figure.largest(inside: page, among: images))
            #expect(figure.placement.rect == expected.placement.rect && figure.bounds == expected.bounds)
            #expect(Figure.printed(in: .zero, imageIndex: nil, among: images) == nil)
        }
    }

    @Test("An index the page doesn't have gives none", arguments: [-1, 100])
    func missingIndex(index: Int) throws {
        try withImages { images in
            #expect(Figure.printed(in: creatureBounds, imageIndex: index, among: images) == nil)
        }
    }
}
