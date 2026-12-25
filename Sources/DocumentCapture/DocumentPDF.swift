import CoreGraphics
import Foundation
import PDFKit

/// Makes the PDF of a captured document: from scanned pages, from files, or by adding pages to one the app keeps.
public enum DocumentPDF {
    /// The longer side of a page made from a picture, in points: a letter-size sheet's 11 inches. The picture keeps
    /// its own shape and every pixel, as the JPEG goes into the PDF as it is.
    static let longerSide: CGFloat = 792

    /// The PDF, one page per JPEG in order; nil when none of them can be read. Each JPEG's pixels must already be
    /// upright: they are drawn as they are, so a page that relied on an orientation tag would land sideways.
    public static func data(jpegPages: [Data]) -> Data? {
        let images = jpegPages.compactMap(image(fromJPEG:))
        guard !images.isEmpty else { return nil }
        let pdf = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdf as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: nil, nil)
        else { return nil }
        for image in images {
            var box = CGRect(origin: .zero, size: pageSize(of: image))
            context.beginPage(mediaBox: &box)
            context.draw(image, in: box)
            context.endPage()
        }
        context.closePDF()
        return pdf as Data
    }

    /// One document of the files, their pages in the order given: a PDF's own pages, and a page for each picture.
    /// Files that are neither, or can't be read, add nothing; nil when no file adds a page.
    public static func document(from files: [URL]) -> CapturedDocument? {
        read(files).document
    }

    /// The document's pages after the existing PDF's own; nil when `existing` isn't a PDF that can be read.
    public static func appending(_ added: CapturedDocument, to existing: Data) -> CapturedDocument? {
        guard let combined = PDFDocument(data: existing), let addition = PDFDocument(data: added.pdf) else {
            return nil
        }
        append(addition, to: combined)
        return capturedDocument(of: combined)
    }

    /// Reads the files into one document, as `document(from:)`, counting those that add nothing.
    static func read(_ files: [URL]) -> CaptureReading {
        read(files.map(FileContents.init(url:)), kind: .files)
    }

    /// Reads the photo library's choices into one document, in order; nil stands for one that couldn't be loaded.
    static func read(photos: [Data?]) -> CaptureReading {
        read(photos.map { $0.map(FileContents.picture) ?? .unreadable }, kind: .photos)
    }

    /// The page a picture fills, its longer side `longerSide` long.
    static func pageSize(of image: CGImage) -> CGSize {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        let scale = longerSide / max(width, height)
        return CGSize(width: (width * scale).rounded(), height: (height * scale).rounded())
    }

    /// A PDF's data as a document; nil when it has no page.
    static func capturedDocument(pdf: Data) -> CapturedDocument? {
        PDFDocument(data: pdf).flatMap(capturedDocument(of:))
    }

    private static func read(_ contents: [FileContents], kind: CaptureReading.Kind) -> CaptureReading {
        let combined = PDFDocument()
        var unread = 0
        for content in contents {
            if let pages = content.pages { append(pages, to: combined) } else { unread += 1 }
        }
        return CaptureReading(kind: kind, document: capturedDocument(of: combined), chosen: contents.count,
                              unread: unread)
    }

    private static func append(_ pages: PDFDocument, to document: PDFDocument) {
        for index in 0..<pages.pageCount {
            guard let page = pages.page(at: index)?.copy() as? PDFPage else { continue }
            document.insert(page, at: document.pageCount)
        }
    }

    private static func capturedDocument(of document: PDFDocument) -> CapturedDocument? {
        guard document.pageCount > 0, let pdf = document.dataRepresentation() else { return nil }
        return CapturedDocument(pdf: pdf, pageCount: document.pageCount)
    }

    /// An image backed by the JPEG itself, which Quartz writes into the PDF without decoding and compressing it
    /// again.
    private static func image(fromJPEG data: Data) -> CGImage? {
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(
            jpegDataProviderSource: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// What one chosen file or picture holds, as pages.
private enum FileContents {
    case pdf(PDFDocument)
    case picture(Data)
    case unreadable

    /// Reads a file, inside its security scope when it was chosen in a picker or dropped.
    init(url: URL) {
        guard url.isFileURL else {
            self = .unreadable
            return
        }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            self = .unreadable
            return
        }
        if let document = PDFDocument(data: data), document.pageCount > 0 {
            self = .pdf(document)
        } else {
            self = .picture(data)
        }
    }

    /// Its pages; nil when it holds none that can be read.
    var pages: PDFDocument? {
        switch self {
        case .pdf(let document):
            document
        case .picture(let data):
            UprightPicture.jpeg(from: data)
                .flatMap { DocumentPDF.data(jpegPages: [$0]) }
                .flatMap(PDFDocument.init(data:))
        case .unreadable:
            nil
        }
    }
}
