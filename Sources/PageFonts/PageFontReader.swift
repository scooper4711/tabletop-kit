import CoreGraphics

/// The fonts of a page's text, read from the page's own drawing commands.
///
/// PDFKit names a font only when it is installed on the device. For any other it says Helvetica, bold or not, and
/// joins text whose font changes in the middle into one run. The PDF itself holds the real names, so these are the
/// same on every device. Find a character's box with PDFKit (`page.selection(for:)?.bounds(for: page)`) and ask
/// `font(at:)`.
public struct PageFontReader: Sendable {
    /// Farther than this from the page's origin, or taller, is a damaged PDF's number, not a place on a page.
    private static let farthest: CGFloat = 100_000
    private static let tallest: CGFloat = 2_000

    /// What the page draws: the spans of text, and the shapes around them.
    public let graphics: PageGraphics
    private let spansByBaseline: [Int: [FontSpan]]

    public init(_ page: CGPDFPage) {
        self.init(PDFContentInterpreter.graphics(of: page))
    }

    init(_ graphics: PageGraphics) {
        self.graphics = graphics
        let placed = graphics.fontSpans.filter { $0.isHorizontal && Self.isOnPage($0.start) && Self.isOnPage($0.end) }
        spansByBaseline = Dictionary(grouping: placed) { Int($0.start.y.rounded(.down)) }
    }

    /// The span whose baseline runs through `box`, a character's box in page coordinates; nil when no horizontal
    /// text was drawn there.
    public func font(at box: CGRect) -> FontSpan? {
        guard !box.isNull, box.height <= Self.tallest, Self.isOnPage(box.origin),
              Self.isOnPage(CGPoint(x: box.maxX, y: box.maxY)) else { return nil }
        // A character's box reaches a fifth of its height below the baseline.
        let baseline = box.minY + box.height * 0.2
        let rows = (Int(box.minY.rounded(.down)) - 1)...Int(box.maxY.rounded(.up))
        return rows.flatMap { spansByBaseline[$0] ?? [] }
            .filter { Self.covers($0, box) }
            .min { first, second in
                let (outside, otherOutside) = (Self.isOutside(first, box), Self.isOutside(second, box))
                if outside != otherOutside { return otherOutside }
                return abs(first.start.y - baseline) < abs(second.start.y - baseline)
            }
    }

    private static func covers(_ span: FontSpan, _ box: CGRect) -> Bool {
        span.start.y >= box.minY - 1 && span.start.y <= box.maxY
            && box.midX >= span.start.x - 1 && box.midX <= span.end.x + 1
    }

    /// Whether the character's middle lies beside the span, within the slack `covers` allows for rounding. A small
    /// raised letter after a bold name lies beside the name, whose baseline can fit its box better than its own.
    private static func isOutside(_ span: FontSpan, _ box: CGRect) -> Bool {
        box.midX < span.start.x || box.midX > span.end.x
    }

    private static func isOnPage(_ point: CGPoint) -> Bool {
        abs(point.x) <= farthest && abs(point.y) <= farthest
    }
}
