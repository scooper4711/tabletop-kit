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

@MainActor
struct DocumentCaptureDeliveryTests {
    /// The documents handed to the app.
    final class Received {
        var documents: [CapturedDocument] = []
    }

    @Test func closingThePickerClearsItsRequest() {
        #expect(DocumentCaptureDelivery.request(.photos, presenting: .photos, isPresented: false) == nil)
        #expect(DocumentCaptureDelivery.request(.photos, presenting: .photos, isPresented: true) == .photos)
    }

    @Test func closingAnotherPickerKeepsTheNewRequest() {
        #expect(DocumentCaptureDelivery.request(.files, presenting: .photos, isPresented: false) == .files)
        #expect(DocumentCaptureDelivery.request(nil, presenting: .camera, isPresented: false) == nil)
    }

    @Test func aDocumentIsHandedToTheApp() async throws {
        let received = Received()
        let page = try TestPictures.picture(width: 850, height: 1100)
        let make: @Sendable () -> CapturedDocument? = { DocumentPDF.document(ofPictures: [page]) }
        await DocumentCaptureDelivery.deliver(to: { received.documents.append($0) }, after: NothingPresented(), make)
        #expect(received.documents.map(\.pageCount) == [1])
    }

    @Test func nothingReadableHandsTheAppNothing() async {
        let received = Received()
        await DocumentCaptureDelivery.deliver(to: { received.documents.append($0) }, after: NothingPresented(), nothing)
        #expect(received.documents.isEmpty)
    }

    /// A picker that closes after `closesAfter` looks, as UIKit keeps it presented until its dismissal has ended.
    final class ClosingPicker: PresentationHost {
        var closesAfter: Int
        private(set) var looks = 0

        init(closesAfter: Int) { self.closesAfter = closesAfter }

        var isPresenting: Bool {
            looks += 1
            return looks <= closesAfter
        }
    }

    /// Makes no document, as when nothing chosen is readable.
    private let nothing: @Sendable () -> CapturedDocument? = { nil }
    private let quickWait = PresentationWait(interval: .milliseconds(1), limit: .seconds(5))

    @Test func theDocumentWaitsUntilThePickerHasGone() async throws {
        let picker = ClosingPicker(closesAfter: 3)
        var looksAtDelivery: [Int] = []
        let page = try TestPictures.picture(width: 850, height: 1100)
        let make: @Sendable () -> CapturedDocument? = { DocumentPDF.document(ofPictures: [page]) }
        await DocumentCaptureDelivery.deliver(to: { _ in looksAtDelivery.append(picker.looks) }, after: picker,
                                              waiting: quickWait, make)
        #expect(looksAtDelivery == [4])
    }

    @Test func aPickerThatNeverGoesDelaysTheDocumentOnlyUntilTheLimit() async throws {
        let received = Received()
        let picker = ClosingPicker(closesAfter: .max)
        let page = try TestPictures.picture(width: 850, height: 1100)
        let wait = PresentationWait(interval: .milliseconds(1), limit: .milliseconds(30))
        let make: @Sendable () -> CapturedDocument? = { DocumentPDF.document(ofPictures: [page]) }
        await DocumentCaptureDelivery.deliver(to: { received.documents.append($0) }, after: picker, waiting: wait, make)
        #expect(received.documents.count == 1)
    }

    @Test func nothingReadableDoesNotWaitForThePicker() async {
        let picker = ClosingPicker(closesAfter: .max)
        await DocumentCaptureDelivery.deliver(to: { _ in Issue.record("delivered nothing readable") }, after: picker,
                                              nothing)
        #expect(picker.looks == 0)
    }

    @Test func aDropMakesOneDocumentOfTheAcceptedFiles() async throws {
        let folder = try TestFolder()
        let files = [
            try folder.file("front.pdf", TestPictures.pdf(pages: 1)),
            try folder.file("notes.txt", Data("not a document".utf8)),
            try folder.file("back.jpg", TestPictures.picture(width: 850, height: 1100))
        ]
        let received = Received()
        let task = try #require(DocumentCaptureSources.files.takeDrop(of: files) { received.documents.append($0) })
        await task.value
        #expect(received.documents.map(\.pageCount) == [2])
    }

    @Test func aDropOfNothingAcceptedIsRefused() throws {
        let folder = try TestFolder()
        let files = [try folder.file("back.jpg", TestPictures.picture(width: 850, height: 1100))]
        #expect(DocumentCaptureSources.pdfFiles.takeDrop(of: files) { _ in } == nil)
    }
}

#if os(macOS)
import AppKit
import SwiftUI

/// The views laid out in a test host. Their buttons aren't pressed: SwiftUI builds no accessibility elements in a
/// test host. What they lay out is checked instead.
@MainActor
struct DocumentCaptureHostedTests {
    /// The size the items take, stacked, with the capture and drop modifiers on them as an app would put them.
    private func itemsSize(_ sources: DocumentCaptureSources) -> CGSize {
        let view = VStack { DocumentCaptureItems(request: .constant(nil), sources: sources) }
            .documentCapture(request: .constant(nil), sources: sources) { _ in }
            .documentDropTarget(sources: sources) { _ in }
        return NSHostingView(rootView: view.fixedSize()).fittingSize
    }

    @Test func eachSourceTheMacHasIsAnItem() {
        let both = itemsSize([.photos, .files])
        let one = itemsSize(.files)
        #expect(one.height > 0)
        #expect(both.height > one.height)
    }

    @Test func theScannerIsNoItemOnTheMac() {
        #expect(itemsSize([.camera, .files]).height == itemsSize(.files).height)
    }

    @Test func aPickerUpLaysOutLikeNone() {
        let view = Text("Form").documentCapture(request: .constant(.files), sources: .files) { _ in }
        #expect(NSHostingView(rootView: view.fixedSize()).fittingSize.width > 0)
    }

    @Test func thePageViewShowsTheDocument() throws {
        let hosted = NSHostingView(rootView: DocumentPageView(pdf: try TestPictures.pdf(pages: 2)))
        hosted.frame = CGRect(x: 0, y: 0, width: 400, height: 500)
        hosted.layoutSubtreeIfNeeded()
        let pdfView = try #require(Self.pdfView(in: hosted))
        #expect(pdfView.document?.pageCount == 2)
    }

    private static func pdfView(in view: NSView) -> PDFView? {
        if let pdfView = view as? PDFView { return pdfView }
        return view.subviews.lazy.compactMap(pdfView(in:)).first
    }
}
#endif
