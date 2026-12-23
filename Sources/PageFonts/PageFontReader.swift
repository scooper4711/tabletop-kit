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

    /// What the page draws: the spans of text, and the shapes around them, in upright coordinates. On a page with a
    /// `/Rotate` these may not be the page's own: turn a rectangle from PDFKit with `upright` before comparing it with
    /// them. Nothing warns a caller who forgets to; it finds no text, or the wrong text.
    public let graphics: PageGraphics
    /// The turn the reader chose so that the page's text reads left to right. It takes the page's own coordinates,
    /// which PDFKit's boxes are in, to the upright ones of `graphics`: `box.applying(upright)`. It turns the crop box,
    /// whose lower left corner stays where the page has it and whose sides swap at 90 and 270 degrees.
    ///
    /// The identity for a page without a `/Rotate`, and for one whose `/Rotate` doesn't bring more of its text level:
    /// a viewer shows such a page sideways, or it has no text. So take this, never the page's rotation, also for the
    /// page's size.
    public let upright: CGAffineTransform
    private let spansByBaseline: [Int: [FontSpan]]

    public init(_ page: CGPDFPage) {
        let turn = page.turnToShow
        let turned = PDFContentInterpreter.graphics(of: page, turnedBy: turn)
        if turn.isIdentity || Self.readsBetter(turned.fontSpans, turnedBy: turn) {
            self.init(turned, upright: turn)
        } else {
            self.init(PDFContentInterpreter.graphics(of: page, turnedBy: .identity))
        }
    }

    /// Whether more text runs level after the turn than before it. A `/Rotate` alone doesn't tell: some sheets have one
    /// while their text is level only in the page's own coordinates. In doubt the page stays as it is.
    private static func readsBetter(_ spans: [FontSpan], turnedBy turn: CGAffineTransform) -> Bool {
        let back = turn.inverted()
        var (after, before): (CGFloat, CGFloat) = (0, 0)
        for span in spans where isOnPage(span.start) && isOnPage(span.end) {
            let length = hypot(span.end.x - span.start.x, span.end.y - span.start.y)
            if FontSpan.isLevel(from: span.start, to: span.end) { after += length }
            if FontSpan.isLevel(from: span.start.applying(back), to: span.end.applying(back)) { before += length }
        }
        return after > before
    }

    init(_ graphics: PageGraphics, upright: CGAffineTransform = .identity) {
        self.graphics = graphics
        self.upright = upright
        let placed = graphics.fontSpans.filter { $0.isHorizontal && Self.isOnPage($0.start) && Self.isOnPage($0.end) }
        spansByBaseline = Dictionary(grouping: placed) { Int($0.start.y.rounded(.down)) }
    }

    /// The span whose baseline runs through `box`, a character's box as PDFKit gives it, in the page's own
    /// coordinates also when the page is turned; nil when no horizontal text was drawn there.
    public func font(at box: CGRect) -> FontSpan? {
        guard !box.isNull, Self.isOnPage(box.origin), Self.isOnPage(CGPoint(x: box.maxX, y: box.maxY))
        else { return nil }
        return uprightFont(at: box.applying(upright))
    }

    private func uprightFont(at box: CGRect) -> FontSpan? {
        guard box.height <= Self.tallest else { return nil }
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
