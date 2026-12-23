import CoreGraphics
import Foundation
import PDFKit

/// A one-page PDF written by hand, whose fonts exist on no device: PDFKit has to stand in Helvetica for them, as it
/// does on an iPad for the fonts of a rulebook, also on a Mac that has those installed.
struct HandwrittenPDF {
    static let bold = font("Madeup-Bold", entries: halfWidths)
    static let regular = font("ABCDEF+Madeup-Regular", entries: halfWidths)

    /// The page's drawing commands. `F1` is the bold font and `F2` the regular one.
    var content: String
    var fonts = ["F1": bold, "F2": regular]
    /// What a form named `Fm` draws, with the page's fonts.
    var form = ""
    /// The page's boxes, and the turn it is shown with.
    var layout = "/MediaBox[0 0 612 792]"

    /// A simple font with these entries, such as its widths. Without a descriptor, PDFKit reads no text in it.
    static func font(_ name: String, entries: String, descriptor: String = "/Flags 32") -> String {
        """
        <</Type/Font/Subtype/TrueType/BaseFont/\(name)/Encoding/WinAnsiEncoding \(entries)
        /FontDescriptor<</Type/FontDescriptor/FontName/\(name)/FontBBox[0 -200 1000 800]/ItalicAngle 0/Ascent 800
        /Descent -200/CapHeight 700/StemV 80 \(descriptor)>>>>
        """
    }

    /// Every character is half as wide as the font size.
    private static let halfWidths = "/FirstChar 32/LastChar 126/Widths["
        + Array(repeating: "500", count: 95).joined(separator: " ") + "]"

    var document: PDFDocument { PDFDocument(data: data)! }
    var page: CGPDFPage { document.page(at: 0)!.pageRef! }

    private var data: Data {
        let fontList = fonts.map { "/\($0.key) \($0.value)" }.joined(separator: " ")
        let formHead = "/Type/XObject/Subtype/Form/BBox[0 0 612 792]/Matrix[1 0 0 1 100 0]"
        let objects = [
            "<</Type/Catalog/Pages 2 0 R>>",
            "<</Type/Pages/Kids[3 0 R]/Count 1>>",
            "<</Type/Page/Parent 2 0 R\(layout)/Contents 4 0 R/Resources 5 0 R>>",
            Self.stream(content),
            "<</Font<<\(fontList)>>/XObject<</Fm 6 0 R>>>>",
            Self.stream(form, head: formHead + "/Resources<</Font<<\(fontList)>>>>")
        ]
        var text = "%PDF-1.4\n"
        var offsets: [Int] = []
        for (index, object) in objects.enumerated() {
            offsets.append(text.utf8.count)
            text += "\(index + 1) 0 obj\n\(object)\nendobj\n"
        }
        let table = text.utf8.count
        text += "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n"
        text += offsets.map { String(format: "%010d 00000 n \n", $0) }.joined()
        text += "trailer<</Size \(objects.count + 1)/Root 1 0 R>>\nstartxref\n\(table)\n%%EOF"
        return Data(text.utf8)
    }

    private static func stream(_ content: String, head: String = "") -> String {
        "<<\(head)/Length \(content.utf8.count)>>stream\n\(content)\nendstream"
    }
}
