import CoreGraphics
import Foundation
import ImageIO
import PDFKit
import Testing
import UniformTypeIdentifiers
@testable import DocumentCapture

/// Pictures and files made in the test, as a scan, a photo or a chosen file would arrive.
enum TestPictures {
    /// A plain gray picture of the given size, encoded as `type`, with an EXIF orientation when one is given
    /// (6: the camera was turned, so the stored pixels lie on their side).
    static func picture(
        width: Int, height: Int, type: UTType = .jpeg, orientation: Int? = nil
    ) throws -> Data {
        let image = try grayImage(width: width, height: height)
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        let properties = orientation.map { [kCGImagePropertyOrientation: $0] as CFDictionary }
        CGImageDestinationAddImage(destination, image, properties)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    /// The pixel size of a picture's data, as stored (orientation not applied).
    static func pixelSize(of data: Data) throws -> CGSize {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        return CGSize(width: image.width, height: image.height)
    }

    /// The EXIF orientation a picture's data says, 1 when it says none.
    static func orientation(of data: Data) throws -> Int {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        return properties?[kCGImagePropertyOrientation] as? Int ?? 1
    }

    /// A PDF of `count` letter pages, as a file someone chose would be.
    static func pdf(pages count: Int) throws -> Data {
        let data = NSMutableData()
        let consumer = try #require(CGDataConsumer(data: data))
        var box = CGRect(x: 0, y: 0, width: 612, height: 792)
        let context = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
        for _ in 0..<count {
            context.beginPage(mediaBox: &box)
            context.endPage()
        }
        context.closePDF()
        return data as Data
    }

    /// The document in `data`.
    static func document(_ data: Data?) throws -> PDFDocument {
        let bytes = try #require(data)
        return try #require(PDFDocument(data: bytes))
    }

    /// The size of a page's media box.
    static func pageSize(_ document: PDFDocument, at index: Int) throws -> CGSize {
        try #require(document.page(at: index)).bounds(for: .mediaBox).size
    }

    /// Whether the PDF holds a JPEG stream as it is: Latin-1 reads any bytes, so the binary streams around the
    /// dictionary don't stop the search.
    static func holdsJPEGStream(_ pdf: Data) throws -> Bool {
        try #require(String(bytes: pdf, encoding: .isoLatin1)).contains("/DCTDecode")
    }

    private static func grayImage(width: Int, height: Int) throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(gray: 0.5, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return try #require(context.makeImage())
    }
}

/// Files written for a test in a folder of their own, removed when the test is done.
final class TestFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DocumentCaptureTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    /// Writes `data` to a file of that name and returns its URL.
    func file(_ name: String, _ data: Data) throws -> URL {
        let file = url.appendingPathComponent(name)
        try data.write(to: file)
        return file
    }
}

extension DocumentPDF {
    /// The document of pictures alone, as the photo library's choices give it.
    static func document(ofPictures pictures: [Data]) -> CapturedDocument? { read(photos: pictures).document }
}
