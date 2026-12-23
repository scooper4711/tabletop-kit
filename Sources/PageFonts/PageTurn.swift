import CoreGraphics

extension CGPDFPage {
    /// Turns the page's own coordinates into upright ones, as a viewer does when the page is stored turned (`/Rotate`).
    /// The crop box's lower left corner stays where the page has it, and its sides swap at 90 and 270 degrees. The
    /// identity for a page that isn't turned.
    var upright: CGAffineTransform {
        let box = getBoxRect(.cropBox)
        guard !box.isNull, !box.isInfinite else { return .identity }
        // A PDF may also say -90 or 450.
        return switch (rotationAngle % 360 + 360) % 360 {
        case 90:
            CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: box.minX - box.minY, ty: box.minY + box.maxX)
        case 180:
            CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: box.minX + box.maxX, ty: box.minY + box.maxY)
        case 270:
            CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: box.minX + box.maxY, ty: box.minY - box.minX)
        default:
            .identity
        }
    }
}
