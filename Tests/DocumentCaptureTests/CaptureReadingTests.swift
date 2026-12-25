import Foundation
import Testing
@testable import DocumentCapture

/// What a capture says when it couldn't read everything chosen (#185).
struct CaptureReadingTests {
    @Test func everyPhotoReadLeavesNothingToAsk() throws {
        let page = try TestPictures.picture(width: 850, height: 1100)
        let reading = DocumentPDF.read(photos: [page, page])
        #expect(reading.incomplete == nil && reading.chosen == 2 && reading.unread == 0)
        #expect(reading.document?.pageCount == 2)
    }

    @Test func filesThatAddNoPageAreCounted() throws {
        let folder = try TestFolder()
        let reading = DocumentPDF.read([
            try folder.file("front.pdf", TestPictures.pdf(pages: 3)),
            try folder.file("damaged.pdf", Data("%PDF-1.7 cut off".utf8)),
            URL(fileURLWithPath: "/no/such/file.jpg")
        ])
        #expect(reading.chosen == 3 && reading.unread == 2)
        let incomplete = try #require(reading.incomplete)
        #expect(incomplete.title == "2 of 3 files could not be read")
        #expect(incomplete.keepTitle == "Keep 3 Pages")
        #expect(incomplete.advice.contains("PDF"))
    }

    @Test func theWordsFitOneAndNone() throws {
        let page = try TestPictures.picture(width: 850, height: 1100)
        let one = try #require(DocumentPDF.read(photos: [nil]).incomplete)
        #expect(one.title == "The photo could not be read" && one.document == nil)
        #expect(one.advice.contains("iCloud"))
        let none = try #require(DocumentPDF.read(photos: [nil, nil]).incomplete)
        #expect(none.title == "None of the 2 photos could be read")
        let rest = try #require(DocumentPDF.read(photos: [page, nil]).incomplete)
        #expect(rest.title == "1 of 2 photos could not be read" && rest.keepTitle == "Keep 1 Page")
    }

    @MainActor @Test func aPhotoThatCantBeLoadedCountsAsUnread() async throws {
        let page = try TestPictures.picture(width: 850, height: 1100)
        let photos = await DocumentCaptureDelivery.contents(of: ["first", "in iCloud", "empty", "last"]) { name in
            if name == "in iCloud" { throw URLError(.notConnectedToInternet) }
            return name == "empty" ? nil : page
        }
        #expect(photos == [page, nil, nil, page])
        #expect(DocumentPDF.read(photos: photos).incomplete?.title == "2 of 4 photos could not be read")
    }
}
