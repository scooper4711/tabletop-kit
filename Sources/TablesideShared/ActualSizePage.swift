import CoreGraphics

/// Draws a PDF page at 100%: one PDF point to one point of paper, whatever the printer's printable area is.
enum ActualSizePage {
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
