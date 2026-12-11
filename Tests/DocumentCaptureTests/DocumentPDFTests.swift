import Foundation
import PDFKit
import Testing
@testable import DocumentCapture

/// Scanned pages as JPEGs, as the scanner hands them over (moved from Chronicle Keeper's `ChroniclePDFTests`).
struct DocumentPDFScanTests {
    @Test func aPortraitScanMakesAPortraitLetterPage() throws {
        let page = try TestPictures.picture(width: 850, height: 1100)
        let pdf = try TestPictures.document(DocumentPDF.data(jpegPages: [page]))
        #expect(pdf.pageCount == 1)
        #expect(try TestPictures.pageSize(pdf, at: 0) == CGSize(width: 612, height: 792))
    }

    @Test func aLandscapeScanStaysLandscape() throws {
        let page = try TestPictures.picture(width: 1100, height: 850)
        let pdf = try TestPictures.document(DocumentPDF.data(jpegPages: [page]))
        #expect(try TestPictures.pageSize(pdf, at: 0) == CGSize(width: 792, height: 612))
    }

    @Test func eachScannedPageBecomesAPageInOrder() throws {
        let pages = [
            try TestPictures.picture(width: 850, height: 1100), try TestPictures.picture(width: 1100, height: 850)
        ]
        let pdf = try TestPictures.document(DocumentPDF.data(jpegPages: pages))
        #expect(pdf.pageCount == 2)
        #expect(try TestPictures.pageSize(pdf, at: 1).width == 792)
    }

    @Test func theJPEGGoesInWithoutBeingCompressedAgain() throws {
        let data = try #require(DocumentPDF.data(jpegPages: [TestPictures.picture(width: 850, height: 1100)]))
        #expect(try TestPictures.holdsJPEGStream(data))
    }

    @Test func pagesThatArentJPEGsAreLeftOut() throws {
        let pages = [Data("not a picture".utf8), try TestPictures.picture(width: 850, height: 1100)]
        #expect(try TestPictures.document(DocumentPDF.data(jpegPages: pages)).pageCount == 1)
    }

    @Test func nothingReadableMakesNoPDF() {
        #expect(DocumentPDF.data(jpegPages: []) == nil)
        #expect(DocumentPDF.data(jpegPages: [Data("not a picture".utf8)]) == nil)
    }
}

/// Chosen files and photos, and pages added to a document the app keeps.
struct DocumentPDFFileTests {
    @Test func filesBecomeOneDocumentInTheOrderGiven() throws {
        let folder = try TestFolder()
        let files = [
            try folder.file("form.pdf", TestPictures.pdf(pages: 2)),
            try folder.file("back.png", TestPictures.picture(width: 1100, height: 850, type: .png))
        ]
        let document = try #require(DocumentPDF.document(from: files))
        #expect(document.pageCount == 2 + 1)
        let pdf = try TestPictures.document(document.pdf)
        #expect(try TestPictures.pageSize(pdf, at: 0) == CGSize(width: 612, height: 792))
        #expect(try TestPictures.pageSize(pdf, at: 2) == CGSize(width: 792, height: 612))
    }

    @Test func aPictureFileTurnedByItsCameraLandsUpright() throws {
        let folder = try TestFolder()
        // Stored landscape, shown portrait: the page must be portrait.
        let photo = try TestPictures.picture(width: 1100, height: 850, orientation: 6)
        let document = try #require(DocumentPDF.document(from: [try folder.file("photo.jpg", photo)]))
        let pdf = try TestPictures.document(document.pdf)
        #expect(try TestPictures.pageSize(pdf, at: 0) == CGSize(width: 612, height: 792))
    }

    @Test func filesThatCantBeReadAddNothing() throws {
        let folder = try TestFolder()
        let files = [
            try folder.file("notes.txt", Data("not a document".utf8)),
            folder.url.appendingPathComponent("missing.pdf"),
            URL(string: "https://example.com/form.pdf")!,
            try folder.file("form.pdf", TestPictures.pdf(pages: 1))
        ]
        #expect(DocumentPDF.document(from: files)?.pageCount == 1)
    }

    @Test func noReadableFileMakesNoDocument() throws {
        let folder = try TestFolder()
        #expect(DocumentPDF.document(from: []) == nil)
        #expect(DocumentPDF.document(from: [try folder.file("notes.txt", Data("text".utf8))]) == nil)
    }

    @Test func photosBecomeOneDocumentInOrder() throws {
        let photos = [
            try TestPictures.picture(width: 850, height: 1100, type: .heic),
            try TestPictures.picture(width: 1100, height: 850)
        ]
        let document = try #require(DocumentPDF.document(ofPictures: photos))
        #expect(document.pageCount == 2)
        #expect(try TestPictures.pageSize(TestPictures.document(document.pdf), at: 1).width == 792)
    }

    @Test func pagesAddedLaterComeAfterTheKeptOnes() throws {
        let kept = try TestPictures.pdf(pages: 1)
        let back = try #require(DocumentPDF.document(ofPictures: [TestPictures.picture(width: 1100, height: 850)]))
        let combined = try #require(DocumentPDF.appending(back, to: kept))
        #expect(combined.pageCount == 2)
        let pdf = try TestPictures.document(combined.pdf)
        #expect(try TestPictures.pageSize(pdf, at: 0) == CGSize(width: 612, height: 792))
        #expect(try TestPictures.pageSize(pdf, at: 1) == CGSize(width: 792, height: 612))
    }

    @Test func addingToSomethingThatIsntAPDFGivesNothing() throws {
        let back = try #require(DocumentPDF.document(ofPictures: [TestPictures.picture(width: 850, height: 1100)]))
        #expect(DocumentPDF.appending(back, to: Data("not a PDF".utf8)) == nil)
    }

    @Test func aDocumentMadeFromPicturesKeepsTheirJPEGs() throws {
        let page = try TestPictures.picture(width: 850, height: 1100)
        let document = try #require(DocumentPDF.document(ofPictures: [page, page]))
        #expect(try TestPictures.holdsJPEGStream(document.pdf))
    }
}
