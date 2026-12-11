import SwiftUI

/// The titles of the menu items that start a capture, so each app can word them for what it keeps.
public struct DocumentCaptureTitles: Sendable, Equatable {
    public var camera: String
    public var photos: String
    public var files: String

    public init(
        camera: String = "Scan Document…", photos: String = "Choose from Photos…", files: String = "Choose File…"
    ) {
        self.camera = camera
        self.photos = photos
        self.files = files
    }

    /// "Scan Document…", "Choose from Photos…" and "Choose File…".
    public static let `default` = DocumentCaptureTitles()

    func title(for request: DocumentCaptureRequest) -> String {
        switch request {
        case .camera: camera
        case .photos: photos
        case .files: files
        }
    }
}

/// The menu items that start a capture, for the app's own `Menu`: one for each source the app offers and the
/// device has. Each sets the request; `documentCapture(request:sources:onCapture:)`, anywhere above, presents it.
public struct DocumentCaptureItems: View {
    @Binding var request: DocumentCaptureRequest?
    let sources: DocumentCaptureSources
    let titles: DocumentCaptureTitles

    public init(
        request: Binding<DocumentCaptureRequest?>, sources: DocumentCaptureSources = .all,
        titles: DocumentCaptureTitles = .default
    ) {
        _request = request
        self.sources = sources
        self.titles = titles
    }

    public var body: some View {
        ForEach(sources.requests(canScan: DocumentCaptureRequest.canScan), id: \.self) { item in
            Button { request = item } label: {
                Label(titles.title(for: item), systemImage: item.symbol)
            }
        }
    }
}

extension DocumentCaptureRequest {
    /// Whether this device has the camera scanner.
    @MainActor static var canScan: Bool {
        #if os(iOS)
        DocumentScanner.isAvailable
        #else
        false
        #endif
    }

    var symbol: String {
        switch self {
        case .camera: "doc.viewfinder"
        case .photos: "photo.on.rectangle"
        case .files: "doc.badge.plus"
        }
    }
}
