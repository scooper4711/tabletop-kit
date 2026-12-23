import CoreGraphics
import Foundation
import PDFObjects
import Testing

@Suite("Objects of a PDF")
struct PDFObjectsTests {
    /// A page whose dictionary holds one object of every kind, and whose content sets a matrix.
    private let page: CGPDFPage = {
        let content = "1 0 0 2 30 40 cm"
        let objects = [
            "<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 100 100] /Contents 4 0 R /Whole 7 /Half 0.5 /Yes true "
                + "/Kind /Icon /Text (Hi) /List [1 2.5 /Name 3] /Inner << /W 12 >> /Picture 4 0 R >>",
            "<< /Length \(content.utf8.count) >>\nstream\n\(content)\nendstream"
        ]
        var pdf = "%PDF-1.7\n"
        var offsets: [Int] = []
        for (index, object) in objects.enumerated() {
            offsets.append(pdf.utf8.count)
            pdf += "\(index + 1) 0 obj\n\(object)\nendobj\n"
        }
        let start = pdf.utf8.count
        pdf += "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n"
        pdf += offsets.map { String(format: "%010d 00000 n \n", $0) }.joined()
        pdf += "trailer\n<< /Size \(objects.count + 1) /Root 1 0 R >>\nstartxref\n\(start)\n%%EOF\n"
        return CGPDFDocument(CGDataProvider(data: Data(pdf.utf8) as CFData)!)!.page(at: 1)!
    }()

    private var dictionary: PDFDictionary { PDFDictionary(ref: page.dictionary!) }

    @Test("Each kind of object is read as itself")
    func readsEachKind() {
        #expect(dictionary.object("Whole")?.integer == 7)
        #expect(dictionary.object("Whole")?.number == 7)
        #expect(dictionary.object("Half")?.number == 0.5)
        #expect(dictionary.object("Yes")?.bool == true)
        #expect(dictionary.object("Kind")?.name == "Icon")
        #expect(dictionary.object("Text")?.bytes == Data("Hi".utf8))
        #expect(dictionary.object("Inner")?.dictionary?.object("W")?.integer == 12)
    }

    @Test("An object of another kind, or none, gives nothing")
    func otherKindsGiveNothing() throws {
        let name = try #require(dictionary.object("Kind"))
        #expect(name.integer == nil && name.number == nil && name.bool == nil && name.bytes == nil)
        #expect(name.array == nil && name.dictionary == nil && name.stream == nil)
        #expect(dictionary.object("Whole")?.name == nil)
        #expect(dictionary.object("Missing") == nil)
    }

    @Test("The first key present counts, for the short names of inline images")
    func firstKeyPresent() {
        #expect(dictionary.object("Inner")?.dictionary?.object("Width", "W")?.integer == 12)
    }

    @Test("An array gives its objects, its numbers, and nothing past its end")
    func readsArrays() throws {
        let list = try #require(dictionary.object("List")?.array)
        #expect(list.count == 4)
        #expect(list.numbers == [1, 2.5, 3])
        #expect(list[2]?.name == "Name")
        #expect(list[4] == nil)
    }

    @Test("A stream gives its dictionary and its bytes")
    func readsStreams() throws {
        let stream = try #require(dictionary.object("Picture")?.stream)
        #expect(stream.dictionary?.object("Length")?.integer == 16)
        let data = try #require(stream.data())
        #expect(data.format == .raw)
        #expect(String(bytes: data.bytes as Data, encoding: .utf8)?.hasPrefix("1 0 0 2 30 40 cm") == true)
    }

    @Test("Six operands make a matrix, in the order they were written")
    func readsMatrix() {
        final class Found { var matrix: CGAffineTransform? }
        let found = Found()
        let table = CGPDFOperatorTableCreate()!
        CGPDFOperatorTableSetCallback(table, "cm") { scanner, info in
            Unmanaged<Found>.fromOpaque(info!).takeUnretainedValue().matrix = PDFOperands(scanner: scanner).matrix()
        }
        let content = CGPDFContentStreamCreateWithPage(page)
        let scanner = CGPDFScannerCreate(content, table, Unmanaged.passUnretained(found).toOpaque())
        #expect(CGPDFScannerScan(scanner))
        #expect(found.matrix == CGAffineTransform(a: 1, b: 0, c: 0, d: 2, tx: 30, ty: 40))
    }
}
