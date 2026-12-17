import PhotosUI
import SwiftUI

extension View {
    /// Presents the capture `request` names: the camera scanner (full screen), the photo library or the file
    /// picker, each allowing several pages. `onCapture` gets the document once the picker or scanner has gone, so
    /// the app can present its own confirmation from there. Canceling, or choosing nothing readable, calls nothing.
    public func documentCapture(
        request: Binding<DocumentCaptureRequest?>, sources: DocumentCaptureSources = .all,
        onCapture: @escaping @MainActor (CapturedDocument) -> Void
    ) -> some View {
        modifier(DocumentCaptureModifier(request: request, sources: sources, onCapture: onCapture))
    }
}

struct DocumentCaptureModifier: ViewModifier {
    @Binding var request: DocumentCaptureRequest?
    let sources: DocumentCaptureSources
    let onCapture: @MainActor (CapturedDocument) -> Void
    @State private var photos: [PhotosPickerItem] = []
    /// A scan, until the scanner has gone.
    @State private var scanned: CapturedDocument?
    /// Where the photo and file pickers are presented from, to hand their document over once they have gone.
    @State private var anchor = PresentationAnchor()

    func body(content: Content) -> some View {
        content
        #if os(iOS)
            .background { PresentationAnchorView(anchor: anchor).frame(width: 0, height: 0).accessibilityHidden(true) }
        #endif
            .photosPicker(isPresented: isPresenting(.photos), selection: $photos, maxSelectionCount: nil,
                          selectionBehavior: .ordered, matching: .images)
            .onChange(of: photos) { _, chosen in take(chosen) }
            .fileImporter(isPresented: isPresenting(.files), allowedContentTypes: sources.fileTypes,
                          allowsMultipleSelection: true) { result in
                if case .success(let files) = result { capture { DocumentPDF.document(from: files) } }
            }
        #if os(iOS)
            .fullScreenCover(isPresented: isPresenting(.camera)) {
                if let scanned { onCapture(scanned) }
                scanned = nil
            } content: {
                DocumentScanner { scanned = $0 }.ignoresSafeArea()
            }
        #endif
    }

    /// Whether the picker for `kind` is up; closing it clears the request.
    private func isPresenting(_ kind: DocumentCaptureRequest) -> Binding<Bool> {
        Binding {
            request == kind
        } set: { isPresented in
            request = DocumentCaptureDelivery.request(request, presenting: kind, isPresented: isPresented)
        }
    }

    private func take(_ chosen: [PhotosPickerItem]) {
        guard !chosen.isEmpty else { return }
        photos = []
        let onCapture = onCapture, anchor = anchor
        Task {
            var pictures: [Data] = []
            for item in chosen {
                if let data = try? await item.loadTransferable(type: Data.self) { pictures.append(data) }
            }
            await DocumentCaptureDelivery.deliver(to: onCapture, after: anchor) { [pictures] in
                DocumentPDF.document(ofPictures: pictures)
            }
        }
    }

    private func capture(_ make: @escaping @Sendable () -> CapturedDocument?) {
        let onCapture = onCapture, anchor = anchor
        Task { await DocumentCaptureDelivery.deliver(to: onCapture, after: anchor, make) }
    }
}

/// How a capture reaches the app, apart from the views that present it.
enum DocumentCaptureDelivery {
    /// The request once the picker for `kind` says whether it is up: closing it clears the request, unless another
    /// capture has been asked for meanwhile.
    static func request(
        _ request: DocumentCaptureRequest?, presenting kind: DocumentCaptureRequest, isPresented: Bool
    ) -> DocumentCaptureRequest? {
        !isPresented && request == kind ? nil : request
    }

    /// Makes the document off the main thread and, when there is one, hands it to the app once `host` presents
    /// nothing more: the picker has gone, so the app can present its own alert or sheet.
    @MainActor
    static func deliver(
        to onCapture: @escaping @MainActor (CapturedDocument) -> Void, after host: PresentationHost,
        waiting wait: PresentationWait = PresentationWait(), _ make: @escaping @Sendable () -> CapturedDocument?
    ) async {
        guard let document = await Task.detached(priority: .userInitiated, operation: make).value else { return }
        await wait.untilClosed(host)
        onCapture(document)
    }
}
