import ArtExtraction
import CoreGraphics
import Foundation
import PDFKit

/// A place given to `prepareArt(of:missingLabelsIn:onPage:)` where no pawn was read, so no label was missed there.
public struct NoLabelMissedError: Error, Equatable {
    public let place: CGRect
    public let pageIndex: Int
}

/// Reads a pawn PDF's art as `ArtLibrary.prepare` does, but as if the labels of the pawns printed at `places` on one
/// page couldn't be read, as when PDFKit raises an exception over one (#232). Throws `NoLabelMissedError` for a place
/// without a pawn.
public func prepareArt(of url: URL, missingLabelsIn places: [CGRect], onPage pageIndex: Int = 0) throws -> PreparedArt {
    guard let document = PDFDocument(url: url), let pages = document.page(at: 0)?.pageRef?.document else {
        throw PawnExtractionError.unreadable(url.lastPathComponent)
    }
    let reader = MissingLabelReader(labels: PDFKitLabelReader(document: document), places: places, pageIndex: pageIndex)
    let extraction = PawnExtractor.extract(from: pages, labels: reader)
    for place in places where !extraction.unnamed.contains(where: {
        $0.pageIndex == pageIndex && place.contains(center(of: $0.rect))
    }) {
        throw NoLabelMissedError(place: place, pageIndex: pageIndex)
    }
    let prepared = try ArtLibrary.prepare(url)
    return PreparedArt(file: prepared.file, title: prepared.title, digest: prepared.digest,
                       byteCount: prepared.byteCount, extraction: extraction)
}

/// Reads no text at the places whose labels are missed.
private struct MissingLabelReader: LabelReader {
    let labels: PDFKitLabelReader
    let places: [CGRect]
    let pageIndex: Int

    func runs(onPage pageIndex: Int, in rect: CGRect) -> [LabelRun] {
        let isMissed = pageIndex == self.pageIndex && places.contains { $0.contains(center(of: rect)) }
        return isMissed ? [] : labels.runs(onPage: pageIndex, in: rect)
    }
}

private func center(of rect: CGRect) -> CGPoint {
    CGPoint(x: rect.midX, y: rect.midY)
}
