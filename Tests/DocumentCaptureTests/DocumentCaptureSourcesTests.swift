import Testing
import UniformTypeIdentifiers
@testable import DocumentCapture

struct DocumentCaptureSourcesTests {
    @Test func everySourceIsOfferedInMenuOrderWhereTheDeviceCanScan() {
        #expect(DocumentCaptureSources.all.requests(canScan: true) == [.camera, .photos, .files])
    }

    @Test func theScannerIsLeftOutWhereTheDeviceCantScan() {
        #expect(DocumentCaptureSources.all.requests(canScan: false) == [.photos, .files])
        #expect(DocumentCaptureSources.camera.requests(canScan: false).isEmpty)
    }

    @Test func eitherFileKindOffersTheFilePicker() {
        #expect(DocumentCaptureSources.pdfFiles.requests(canScan: true) == [.files])
        #expect(DocumentCaptureSources.pictureFiles.requests(canScan: true) == [.files])
        #expect(DocumentCaptureSources.photos.requests(canScan: true) == [.photos])
    }

    @Test func fileTypesFollowTheFileKinds() {
        #expect(DocumentCaptureSources.files.fileTypes == [.pdf, .image])
        #expect(DocumentCaptureSources.pdfFiles.fileTypes == [.pdf])
        #expect(DocumentCaptureSources([.camera, .photos]).fileTypes.isEmpty)
    }

    @Test func onlyTheChosenFileKindsAreAccepted() {
        #expect(DocumentCaptureSources.pdfFiles.accepts(.pdf))
        #expect(!DocumentCaptureSources.pdfFiles.accepts(.jpeg))
        #expect(DocumentCaptureSources.pictureFiles.accepts(.heic))
        #expect(!DocumentCaptureSources.files.accepts(.plainText))
    }
}
