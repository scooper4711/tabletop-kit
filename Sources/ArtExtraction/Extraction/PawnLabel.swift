import CoreGraphics
import CoreText
import Foundation
import os
import PDFKit
import PDFKitSafety

/// A stretch of text printed in one font size.
package struct LabelRun: Equatable {
    let text: String
    let fontSize: CGFloat
}

/// Reads the text printed inside an area of a page.
package protocol LabelReader {
    func runs(onPage pageIndex: Int, in rect: CGRect) -> [LabelRun]
}

/// Reads labels with PDFKit.
package struct PDFKitLabelReader: LabelReader {
    let document: PDFDocument

    private static let log = Logger(subsystem: "io.github.scooper4711.tabletop-kit", category: "PawnLabel")

    package init(document: PDFDocument) {
        self.document = document
    }

    package func runs(onPage pageIndex: Int, in rect: CGRect) -> [LabelRun] {
        guard let selection = document.page(at: pageIndex)?.selection(for: rect) else { return [] }
        return Self.runs(of: selection)
    }

    /// The runs of a selection's text. PDFKit has raised an exception reading a label's text (#232): when it does
    /// so twice, that label reads as no text, so its pawn comes in without a name, for the user to name.
    static func runs(of selection: PDFSelection) -> [LabelRun] {
        let text: NSAttributedString
        do {
            text = try PDFKitSafety.attributedString(of: selection)
        } catch {
            log.error("Read a pawn label as no text: \(error.localizedDescription, privacy: .public)")
            return []
        }
        return runs(in: text)
    }

    /// The runs of a label's text, without its pictures and what stands in for them.
    static func runs(in text: NSAttributedString) -> [LabelRun] {
        var runs: [LabelRun] = []
        text.enumerateAttribute(.font, in: NSRange(location: 0, length: text.length)) { font, range, _ in
            let piece = (text.string as NSString).substring(with: range)
            guard piece.unicodeScalars.contains(where: Self.isText) else { return }
            runs.append(LabelRun(text: Self.withoutPictures(piece), fontSize: Self.pointSize(of: font)))
        }
        return runs
    }

    /// The text without the object replacement characters PDFKit reads a picture as, at the picture's size, which
    /// would otherwise be the label's largest text, nor control characters. A line break becomes a space, so a name
    /// on two lines keeps its words apart (#282), except after a word's hyphen: "HALF-" and "ORC" are "HALF-ORC".
    /// `ArtKey` leaves spaces out, so the art's key doesn't depend on it.
    static func withoutPictures(_ text: String) -> String {
        let hyphenated = text.replacingOccurrences(of: #"(?<=\S)-[ \t]*[\r\n]+"#, with: "-",
                                                   options: .regularExpression)
        return String(String.UnicodeScalarView(hyphenated.unicodeScalars.compactMap { scalar in
            if isText(scalar) { return scalar }
            return scalar == "\n" || scalar == "\r" ? " " : nil
        }))
    }

    /// False for a picture and for control characters, line breaks among them: a run of only those, such as a
    /// picture and the break after it, is no text at all.
    private static func isText(_ scalar: Unicode.Scalar) -> Bool {
        scalar != "\u{FFFC}" && !CharacterSet.controlCharacters.contains(scalar)
    }

    /// The size of a font attribute: an `NSFont` on the Mac, a `UIFont` on the iPad, both of them `CTFont`s.
    static func pointSize(of font: Any?) -> CGFloat {
        guard let font, CFGetTypeID(font as CFTypeRef) == CTFontGetTypeID() else { return 0 }
        // The type ID was checked above, so the cast cannot fail.
        return CTFontGetSize(font as! CTFont) // swiftlint:disable:this force_cast
    }
}

/// Turns the text printed in a pawn's foot into its name.
enum PawnLabel {
    private static let minorWords: Set<String> = ["a", "an", "and", "as", "at", "for", "in", "of", "on", "or",
                                                  "the", "to", "with"]

    /// Text this much smaller than the largest is fine print: the copyright line or a reference code.
    static let finePrintRatio: CGFloat = 0.8

    /// The name in a pawn's label: its largest text, with lines joined, spacing collapsed and title case.
    static func name(from runs: [LabelRun]) -> String {
        let largest = runs.map(\.fontSize).max() ?? 0
        let text = runs.filter { $0.fontSize >= largest * finePrintRatio }.map(\.text).joined(separator: " ")
        let withoutCopyright = text.replacingOccurrences(of: "©[^\n]*", with: " ", options: .regularExpression)
        let words = undoubled(withoutCopyright).split(whereSeparator: \.isWhitespace).map(String.init)
        return titleCase(words).trimmingCharacters(in: CharacterSet(charactersIn: ",;: "))
    }

    /// Text shorter than this is never treated as doubled, so a name such as "Mimi" is left alone.
    static let shortestDoubled = 10

    /// Some labels are drawn twice (a fill and an outline), so each chunk of text is read twice in a row:
    /// "ALGHOLLTHU, U ALGHOLLTHU, UGOTHOL GOTHOL". This keeps one copy of each chunk, with the spacing that
    /// followed the chunk's second copy. Text that is not doubled throughout is returned unchanged.
    static func undoubled(_ text: String) -> String {
        let characters = Array(text)
        let letters = characters.indices.filter { !characters[$0].isWhitespace }
        var unsplittable: Set<Int> = []
        guard letters.count >= shortestDoubled,
              let chunks = doubledChunks(letters.map { characters[$0] }, from: 0, unsplittable: &unsplittable)
        else { return text }
        var result = ""
        var position = 0
        for length in chunks {
            let firstCopy = letters[position]...letters[position + length - 1]
            let afterSecondCopy = letters[position + 2 * length - 1] + 1
            let next = position + 2 * length < letters.count ? letters[position + 2 * length] : characters.count
            result += String(characters[firstCopy]) + String(characters[afterSecondCopy..<next])
            position += 2 * length
        }
        return result
    }

    /// Chunk lengths that split `letters` from `start` into chunks each repeated once, longest chunks first.
    /// `unsplittable` remembers the starts already found to have no split, so text that repeats a lot without
    /// being doubled throughout ("AAAA…B") is rejected in polynomial time rather than retried every way.
    private static func doubledChunks(_ letters: [Character], from start: Int,
                                      unsplittable: inout Set<Int>) -> [Int]? {
        if start == letters.count { return [] }
        if unsplittable.contains(start) { return nil }
        for length in stride(from: (letters.count - start) / 2, through: 1, by: -1)
        where letters[start..<start + length] == letters[start + length..<start + 2 * length] {
            if let rest = doubledChunks(letters, from: start + 2 * length, unsplittable: &unsplittable) {
                return [length] + rest
            }
        }
        unsplittable.insert(start)
        return nil
    }

    /// Paizo prints names in capitals; this restores ordinary capitalization, keeping minor words lowercase.
    static func titleCase(_ words: [String]) -> String {
        words.enumerated().map { index, word in
            let lower = word.lowercased()
            if index > 0, minorWords.contains(lower) { return lower }
            return capitalized(lower)
        }.joined(separator: " ")
    }

    /// Capitalizes each part of a word split by hyphens, keeping leading punctuation such as quotes.
    private static func capitalized(_ word: String) -> String {
        word.split(separator: "-", omittingEmptySubsequences: false).map { part -> String in
            guard let first = part.firstIndex(where: \.isLetter) else { return String(part) }
            return part[..<first] + part[first].uppercased() + part[part.index(after: first)...]
        }.joined(separator: "-")
    }
}
