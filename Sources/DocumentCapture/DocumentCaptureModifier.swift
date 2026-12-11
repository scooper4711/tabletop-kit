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

    func body(content: Content) -> some View {
        content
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
            if !isPresented, request == kind { request = nil }
        }
    }

    private func take(_ chosen: [PhotosPickerItem]) {
        guard !chosen.isEmpty else { return }
        photos = []
        Task {
            var pictures: [Data] = []
            for item in chosen {
                if let data = try? await item.loadTransferable(type: Data.self) { pictures.append(data) }
            }
            capture { [pictures] in DocumentPDF.document(ofPictures: pictures) }
        }
    }

    /// Makes the document off the main thread, and hands it to the app when there is one.
    private func capture(_ make: @escaping @Sendable () -> CapturedDocument?) {
        let onCapture = onCapture
        Task {
            guard let document = await Task.detached(priority: .userInitiated, operation: make).value else { return }
            onCapture(document)
        }
    }
}
