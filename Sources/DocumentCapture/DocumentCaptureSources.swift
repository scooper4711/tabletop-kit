import UniformTypeIdentifiers

/// Where the app lets a document come from.
public struct DocumentCaptureSources: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) { self.rawValue = rawValue }

    /// The camera scanner, on an iPhone or iPad that can scan.
    public static let camera = DocumentCaptureSources(rawValue: 1 << 0)
    /// Pictures from the photo library.
    public static let photos = DocumentCaptureSources(rawValue: 1 << 1)
    /// PDF files, from the file picker or a drop.
    public static let pdfFiles = DocumentCaptureSources(rawValue: 1 << 2)
    /// Picture files (JPEG, PNG, HEIC and the rest), from the file picker or a drop.
    public static let pictureFiles = DocumentCaptureSources(rawValue: 1 << 3)

    /// PDFs and pictures from files.
    public static let files: DocumentCaptureSources = [.pdfFiles, .pictureFiles]
    /// Every source.
    public static let all: DocumentCaptureSources = [.camera, .photos, .files]

    /// The kinds of file the file picker and drops accept.
    public var fileTypes: [UTType] {
        var types: [UTType] = []
        if contains(.pdfFiles) { types.append(.pdf) }
        if contains(.pictureFiles) { types.append(.image) }
        return types
    }

    /// Whether a file of this kind is one the sources accept.
    func accepts(_ type: UTType) -> Bool {
        fileTypes.contains { type.conforms(to: $0) }
    }

    /// The captures to offer, in menu order, given whether the device can scan.
    func requests(canScan: Bool) -> [DocumentCaptureRequest] {
        var requests: [DocumentCaptureRequest] = []
        if contains(.camera), canScan { requests.append(.camera) }
        if contains(.photos) { requests.append(.photos) }
        if !fileTypes.isEmpty { requests.append(.files) }
        return requests
    }
}

/// The capture the user started from the menu. The app keeps an optional one in `@State` and hands its binding to
/// `DocumentCaptureItems` and `documentCapture(request:sources:onCapture:)`.
public enum DocumentCaptureRequest: Sendable, Hashable {
    case camera
    case photos
    case files
}
