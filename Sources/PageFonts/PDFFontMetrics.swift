import CoreGraphics
import Foundation
import PDFObjects

/// The parts of a PDF font needed to follow text across a page: its real name, which says whether
/// it is bold or italic, and its glyph widths, which say how far each string advances.
public final class PDFFontMetrics {
    private static let defaultWidth: CGFloat = 0.5
    private static let monospacedWidth: CGFloat = 0.6
    /// The codes a font can have. A damaged PDF may name any number.
    private static let codes = 0...65_535

    /// The font's name without the subset prefix (`ABCDEF+`).
    public let name: String
    public let isBold: Bool
    public let isItalic: Bool
    /// Composite fonts address glyphs with two bytes; simple fonts with one.
    let bytesPerCode: Int

    /// Glyph widths as a fraction of the font size.
    private let widths: [Int: CGFloat]
    private let fallbackWidth: CGFloat

    /// Reads a font's dictionary, wherever the PDF keeps it: a page's resources, or a form's.
    public convenience init(font: CGPDFDictionaryRef) {
        self.init(font: PDFDictionary(ref: font))
    }

    init(font: PDFDictionary) {
        let subtype = font.object("Subtype")?.name
        let descendant = font.object("DescendantFonts")?.array?[0]?.dictionary
        let descriptor = (descendant ?? font).object("FontDescriptor")?.dictionary
        let baseName = font.object("BaseFont")?.name ?? font.object("Name")?.name ?? "Unknown"
        name = baseName.split(separator: "+").last.map(String.init) ?? baseName
        (isBold, isItalic) = Self.traits(name: name, descriptor: descriptor)
        bytesPerCode = subtype == "Type0" ? 2 : 1
        if let descendant {
            widths = Self.compositeWidths(descendant)
            fallbackWidth = (descendant.object("DW")?.number ?? 1000) / 1000
        } else {
            // Type 3 fonts measure glyphs in their own space rather than in thousandths.
            let scale = subtype == "Type3" ? font.object("FontMatrix")?.array?[0]?.number ?? 0.001 : 0.001
            let declared = Self.simpleWidths(font, scale: scale)
            widths = declared.isEmpty ? StandardFontWidths.widths(ofFontNamed: name) : declared
            fallbackWidth = descriptor?.object("MissingWidth")?.number.map { $0 * scale }
                ?? (name.contains("Courier") ? Self.monospacedWidth : Self.defaultWidth)
        }
    }

    func width(ofCode code: Int) -> CGFloat {
        widths[code] ?? fallbackWidth
    }

    /// Reads weight and slant from the name, backed up by the descriptor's flags.
    private static func traits(name: String, descriptor: PDFDictionary?) -> (isBold: Bool, isItalic: Bool) {
        let lowered = name.lowercased()
        let flags = descriptor?.object("Flags")?.integer ?? 0
        let weight = descriptor?.object("FontWeight")?.number ?? 400
        let boldWords = ["bold", "black", "heavy", "semibold", "demi"]
        let italicWords = ["italic", "oblique"]
        let isBold = boldWords.contains(where: lowered.contains) || weight >= 600 || flags & (1 << 18) != 0
        let isItalic = italicWords.contains(where: lowered.contains) || lowered.hasSuffix("-it")
            || flags & (1 << 6) != 0
        return (isBold, isItalic)
    }

    private static func simpleWidths(_ font: PDFDictionary, scale: CGFloat) -> [Int: CGFloat] {
        guard let first = font.object("FirstChar")?.integer, let list = font.object("Widths")?.array?.numbers
        else { return [:] }
        guard codes.contains(first) else { return [:] }
        return Dictionary(uniqueKeysWithValues: list.enumerated().map { (first + $0.offset, $0.element * scale) })
    }

    /// A composite font's `W` array mixes two forms: `first [w1 w2 …]` and `first last w`.
    private static func compositeWidths(_ descendant: PDFDictionary) -> [Int: CGFloat] {
        guard let entries = descendant.object("W")?.array else { return [:] }
        var widths: [Int: CGFloat] = [:]
        var index = 0
        while index + 1 < entries.count, let first = entries[index]?.integer, codes.contains(first) {
            if let list = entries[index + 1]?.array?.numbers {
                for (offset, width) in list.enumerated() { widths[first + offset] = width / 1000 }
                index += 2
            } else if let last = entries[index + 1]?.integer, let width = entries[index + 2]?.number, last >= first {
                for code in first...min(last, codes.upperBound) { widths[code] = width / 1000 }
                index += 3
            } else {
                break
            }
        }
        return widths
    }
}
