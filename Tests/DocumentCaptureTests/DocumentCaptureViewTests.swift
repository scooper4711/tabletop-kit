import Foundation
import PDFKit
import Testing
@testable import DocumentCapture

struct DocumentDropTests {
    @Test func onlyFilesOfTheAcceptedKindsAreTakenInOrder() throws {
        let urls = [
            URL(fileURLWithPath: "/forms/back.heic"),
            URL(fileURLWithPath: "/forms/notes.txt"),
            URL(fileURLWithPath: "/forms/front.PDF"),
            URL(string: "https://example.com/form.pdf")!
        ]
        #expect(DocumentCaptureSources.files.acceptedFiles(urls) == [urls[0], urls[2]])
        #expect(DocumentCaptureSources.pdfFiles.acceptedFiles(urls) == [urls[2]])
    }

    @Test func sourcesWithoutFilesAcceptNoDrop() {
        let urls = [URL(fileURLWithPath: "/forms/front.pdf")]
        #expect(DocumentCaptureSources([.camera, .photos]).acceptedFiles(urls).isEmpty)
    }
}

struct DocumentCaptureTitlesTests {
    @Test func eachCaptureHasItsTitleAndSymbol() {
        let titles = DocumentCaptureTitles(camera: "Scan Sheet…", files: "Attach PDF…")
        #expect(titles.title(for: .camera) == "Scan Sheet…")
        #expect(titles.title(for: .photos) == "Choose from Photos…")
        #expect(titles.title(for: .files) == "Attach PDF…")
        #expect(Set([DocumentCaptureRequest.camera, .photos, .files].map(\.symbol)).count == 3)
    }

    @MainActor @Test func theMacHasNoScanner() {
        #if os(macOS)
        #expect(!DocumentCaptureRequest.canScan)
        #endif
    }
}

@MainActor
struct DocumentPageViewTests {
    @Test func theDocumentIsReadAgainOnlyWhenItChanges() throws {
        let first = try TestPictures.pdf(pages: 1)
        let view = DocumentPageView(pdf: first)
        let pdfView = view.makePDFView()
        let coordinator = view.makeCoordinator()
        #expect(pdfView.autoScales)

        view.show(in: pdfView, coordinator: coordinator)
        let shown = try #require(pdfView.document)
        view.show(in: pdfView, coordinator: coordinator)
        #expect(pdfView.document === shown)

        DocumentPageView(pdf: try TestPictures.pdf(pages: 2)).show(in: pdfView, coordinator: coordinator)
        #expect(pdfView.document?.pageCount == 2)
    }
}
