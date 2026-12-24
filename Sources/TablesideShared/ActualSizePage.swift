import CoreGraphics
import Foundation

/// Why a PDF could not be printed.
public enum ActualSizePrintError: Error, Equatable, LocalizedError {
    /// The data for the job of this title isn't a PDF, or is one that needs a password.
    case unreadablePDF(title: String)

    public var errorDescription: String? {
        switch self {
        case .unreadablePDF(let title): "Printing “\(title)” failed: its PDF can't be read."
        }
    }
}

/// Draws a PDF page at 100%: one PDF point to one point of paper, whatever the printer's printable area is.
enum ActualSizePage {
    /// The PDF in `data`, for the print job of that title.
    static func document(in data: Data, title: String) throws -> CGPDFDocument {
        guard let provider = CGDataProvider(data: data as CFData), let document = CGPDFDocument(provider),
              document.isUnlocked, document.numberOfPages > 0
        else { throw ActualSizePrintError.unreadablePDF(title: title) }
        return document
    }

    /// Whether pages laid out for this paper need the print job turned. In a portrait job, a page wider than high loses
    /// what is right of the paper's short edge.
    static func isLandscape(_ paperSize: CGSize) -> Bool { paperSize.width > paperSize.height }

    /// The paper to ask a printer for: printers list theirs upright, also for a job that is turned.
    static func uprightSize(_ paperSize: CGSize) -> CGSize {
        CGSize(width: min(paperSize.width, paperSize.height), height: max(paperSize.width, paperSize.height))
    }

    /// Draws `page` with the top left corner of its media box at the top left corner of `paper`.
    ///
    /// The context has its origin at the top left, as UIKit's have. A `/Rotate` entry in the page is ignored: neither
    /// Mapsmith nor Pawn Shop writes one.
    static func draw(_ page: CGPDFPage, in context: CGContext, paper: CGRect) {
        let box = page.getBoxRect(.mediaBox)
        context.saveGState()
        // A PDF page has its origin at the bottom left.
        context.translateBy(x: paper.minX, y: paper.minY + box.height)
        context.scaleBy(x: 1, y: -1)
        context.translateBy(x: -box.minX, y: -box.minY)
        context.drawPDFPage(page)
        context.restoreGState()
    }
}
