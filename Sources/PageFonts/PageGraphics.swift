import CoreGraphics

/// One string drawn in one font: where its baseline starts and ends on the page.
public struct FontSpan: Equatable, Sendable {
    /// The font's name as the PDF gives it, without a subset's prefix ("ABCDEF+").
    public let fontName: String
    public let isBold: Bool
    public let isItalic: Bool
    /// The font size as it appears on the page, after every scaling.
    public let size: CGFloat
    public let start: CGPoint
    public let end: CGPoint

    public init(fontName: String, isBold: Bool, isItalic: Bool, size: CGFloat, start: CGPoint, end: CGPoint) {
        self.fontName = fontName
        self.isBold = isBold
        self.isItalic = isItalic
        self.size = size
        self.start = start
        self.end = end
    }

    /// False for sideways and slanted text, which `PageFontReader.font(at:)` doesn't find.
    public var isHorizontal: Bool { Self.isLevel(from: start, to: end) }

    static func isLevel(from start: CGPoint, to end: CGPoint) -> Bool {
        abs(start.y - end.y) < 1 && end.x >= start.x
    }
}

/// What a page's drawing commands say, in upright coordinates (origin bottom left): the page's own, or those after the
/// turn on a page whose `/Rotate` brings more of its text level. A rectangle from PDFKit goes through
/// `PageFontReader.upright` first.
public struct PageGraphics: Equatable, Sendable {
    /// Each run of text and the font it is set in, in drawing order.
    public internal(set) var fontSpans: [FontSpan] = []
    /// Filled shapes and outlined frames big enough to sit behind a block of text.
    public internal(set) var panels: [CGRect] = []
    /// Where images are placed.
    public internal(set) var images: [CGRect] = []
    /// Thin horizontal lines, which can fence off a passage of text.
    public internal(set) var rules: [CGRect] = []
}
