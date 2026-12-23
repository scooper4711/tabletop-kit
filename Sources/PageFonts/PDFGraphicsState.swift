import CoreGraphics

/// The part of PDF's graphics state that decides where text and shapes land.
struct PDFGraphicsState {
    var transform = CGAffineTransform.identity
    var lineWidth: CGFloat = 1
    /// White fills are ignored: on a white page they do not frame anything.
    var fillsWhite = false

    var font: PDFFontMetrics?
    var fontSize: CGFloat = 0
    var characterSpacing: CGFloat = 0
    var wordSpacing: CGFloat = 0
    var horizontalScale: CGFloat = 1
    var leading: CGFloat = 0
}

/// The bounding box of the path under construction, in upright coordinates.
struct PDFPathBounds {
    private(set) var box = CGRect.null

    mutating func add(_ point: CGPoint, transform: CGAffineTransform) {
        let placed = point.applying(transform)
        box = box.union(CGRect(origin: placed, size: .zero))
    }

    mutating func add(_ rect: CGRect, transform: CGAffineTransform) {
        for corner in [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                       CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)] {
            add(corner, transform: transform)
        }
    }

    mutating func reset() {
        box = .null
    }
}
