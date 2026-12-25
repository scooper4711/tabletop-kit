import Foundation
import PDFKit
import SwiftUI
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
    /// What was handed to the app, and what the user is asked about.
    @MainActor
    final class Received {
        var documents: [CapturedDocument] = []
        var incomplete: [IncompleteCapture] = []

        var receiver: CaptureReceiver {
            CaptureReceiver { self.documents.append($0) } onIncomplete: { self.incomplete.append($0) }
        }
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
        let read: @Sendable () -> CaptureReading = { DocumentPDF.read(photos: [page]) }
        await DocumentCaptureDelivery.deliver(to: received.receiver, after: NothingPresented(), read)
        #expect(received.documents.map(\.pageCount) == [1])
    }

    @Test func aCaptureThatLacksAPhotoAsksBeforeTheAppGetsIt() async throws {
        let received = Received()
        let page = try TestPictures.picture(width: 850, height: 1100)
        await DocumentCaptureDelivery.deliver(to: received.receiver, after: NothingPresented()) {
            DocumentPDF.read(photos: [page, nil, page])
        }
        #expect(received.documents.isEmpty)
        #expect(received.incomplete.map(\.title) == ["1 of 3 photos could not be read"])
        #expect(received.incomplete.first?.document?.pageCount == 2)
    }

    @Test func nothingReadableHandsTheAppNothingAndSaysSo() async {
        let received = Received()
        await DocumentCaptureDelivery.deliver(to: received.receiver, after: NothingPresented()) {
            DocumentPDF.read(photos: [nil, Data("no picture".utf8)])
        }
        #expect(received.documents.isEmpty)
        #expect(received.incomplete.count == 1 && received.incomplete.first?.document == nil)
    }

    @Test func theScannerIsPresentedOnlyWhereTheDeviceCanScan() {
        #expect(DocumentCaptureDelivery.isPresenting(.camera, for: .camera, canScan: true))
        #expect(!DocumentCaptureDelivery.isPresenting(.camera, for: .camera, canScan: false))
        #expect(DocumentCaptureDelivery.isPresenting(.photos, for: .photos, canScan: false))
        #expect(!DocumentCaptureDelivery.isPresenting(.photos, for: .files, canScan: true))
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

    private let quickWait = PresentationWait(interval: .milliseconds(1), limit: .seconds(5))

    @Test func theDocumentWaitsUntilThePickerHasGone() async throws {
        let picker = ClosingPicker(closesAfter: 3)
        var looksAtDelivery: [Int] = []
        let receiver = CaptureReceiver { _ in looksAtDelivery.append(picker.looks) } onIncomplete: { _ in }
        let page = try TestPictures.picture(width: 850, height: 1100)
        let read: @Sendable () -> CaptureReading = { DocumentPDF.read(photos: [page]) }
        await DocumentCaptureDelivery.deliver(to: receiver, after: picker, waiting: quickWait, read)
        #expect(looksAtDelivery == [4])
    }

    @Test func aPickerThatNeverGoesDelaysTheDocumentOnlyUntilTheLimit() async throws {
        let received = Received()
        let picker = ClosingPicker(closesAfter: .max)
        let page = try TestPictures.picture(width: 850, height: 1100)
        let wait = PresentationWait(interval: .milliseconds(1), limit: .milliseconds(30))
        let read: @Sendable () -> CaptureReading = { DocumentPDF.read(photos: [page]) }
        await DocumentCaptureDelivery.deliver(to: received.receiver, after: picker, waiting: wait, read)
        #expect(received.documents.count == 1)
    }

    /// An alert presented over a picker that is still closing is dropped without a word.
    @Test func theQuestionWaitsUntilThePickerHasGone() async {
        let picker = ClosingPicker(closesAfter: 3)
        var looksAtQuestion: [Int] = []
        let receiver = CaptureReceiver { _ in } onIncomplete: { _ in looksAtQuestion.append(picker.looks) }
        await DocumentCaptureDelivery.deliver(to: receiver, after: picker, waiting: quickWait) {
            DocumentPDF.read(photos: [nil])
        }
        #expect(looksAtQuestion == [4])
    }

    /// An app may ask something of its own about the document, which the closing alert would swallow.
    @Test func aKeptDocumentWaitsUntilTheAlertHasGone() async throws {
        let alert = ClosingPicker(closesAfter: 3)
        let page = try TestPictures.picture(width: 850, height: 1100)
        let kept = try #require(DocumentPDF.read(photos: [page, nil]).incomplete?.document)
        var looksAtDelivery: [Int] = []
        await DocumentCaptureDelivery.hand(kept, to: { _ in looksAtDelivery.append(alert.looks) }, after: alert,
                                           waiting: quickWait)
        #expect(looksAtDelivery == [4])
    }

    @Test func closingTheAlertEndsTheQuestion() throws {
        var incomplete = DocumentPDF.read(photos: [nil]).incomplete
        let alert = IncompleteCaptureAlert(incomplete: Binding { incomplete } set: { incomplete = $0 }) { _ in }
        #expect(alert.isAsking.wrappedValue)
        alert.isAsking.wrappedValue = true
        #expect(incomplete != nil)
        alert.isAsking.wrappedValue = false
        #expect(incomplete == nil && !alert.isAsking.wrappedValue)
    }

    @Test func choosingNothingSaysNothing() async {
        let received = Received()
        let picker = ClosingPicker(closesAfter: .max)
        await DocumentCaptureDelivery.deliver(to: received.receiver, after: picker) { DocumentPDF.read(photos: []) }
        #expect(received.documents.isEmpty && received.incomplete.isEmpty && picker.looks == 0)
    }

    @Test func aDropGivesTheFilesThatCouldBeRead() async throws {
        let folder = try TestFolder()
        let files = [
            try folder.file("front.pdf", TestPictures.pdf(pages: 1)),
            try folder.file("back.jpg", Data("damaged".utf8))
        ]
        let received = Received()
        await DocumentCaptureSources.files.takeDrop(of: files) { received.documents.append($0) }?.value
        #expect(received.documents.map(\.pageCount) == [1])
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

    @Test func theAlertHasKeepOnlyWhenThereIsSomethingToKeep() throws {
        let page = try TestPictures.picture(width: 850, height: 1100)
        let some = try #require(DocumentPDF.read(photos: [page, nil]).incomplete)
        let none = try #require(DocumentPDF.read(photos: [nil]).incomplete)
        let height = { (incomplete: IncompleteCapture) in
            let buttons = VStack { IncompleteCaptureAlert.buttons(for: incomplete) { _ in } }
            return NSHostingView(rootView: buttons.fixedSize()).fittingSize.height
        }
        #expect(height(none) > 0)
        #expect(height(some) > height(none))
    }

    @Test func aViewInAWindowKeepsItsSizeWithNoCaptureUp() {
        let plain = NSHostingView(rootView: Text("Form").fixedSize())
        let capturing = NSHostingView(rootView: Text("Form").fixedSize()
            .documentCapture(request: .constant(nil), sources: .all) { _ in })
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: .borderless,
                              backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = capturing
        capturing.layoutSubtreeIfNeeded()
        #expect(capturing.fittingSize == plain.fittingSize)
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
