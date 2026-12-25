import PhotosUI
import SwiftUI

extension View {
    /// Presents the capture `request` names: the camera scanner (full screen), the photo library or the file
    /// picker, each allowing several pages. `onCapture` gets the document once the picker or scanner has gone, so
    /// the app can present its own confirmation from there. When some of the photos or files can't be read, an alert
    /// asks first whether to keep the rest. Canceling, or choosing nothing readable, calls nothing.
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
    /// A capture that lacks something chosen, while its alert asks what to do.
    @State private var incomplete: IncompleteCapture?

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
                if case .success(let files) = result { capture { DocumentPDF.read(files) } }
            }
            .modifier(IncompleteCaptureAlert(incomplete: $incomplete, onKeep: keep))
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
            DocumentCaptureDelivery.isPresenting(kind, for: request)
        } set: { isPresented in
            request = DocumentCaptureDelivery.request(request, presenting: kind, isPresented: isPresented)
        }
    }

    private func take(_ chosen: [PhotosPickerItem]) {
        guard !chosen.isEmpty else { return }
        photos = []
        Task {
            let pictures = await DocumentCaptureDelivery.contents(of: chosen) {
                try await $0.loadTransferable(type: Data.self)
            }
            capture { DocumentPDF.read(photos: pictures) }
        }
    }

    private func capture(_ read: @escaping @Sendable () -> CaptureReading) {
        let receiver = CaptureReceiver(onCapture: onCapture) { incomplete = $0 }
        let anchor = anchor
        Task { await DocumentCaptureDelivery.deliver(to: receiver, after: anchor, read) }
    }

    /// Hands over what could be read once the alert has gone, as after a picker.
    private func keep(_ document: CapturedDocument) {
        let onCapture = onCapture, anchor = anchor
        Task { await DocumentCaptureDelivery.hand(document, to: onCapture, after: anchor) }
    }
}

/// Where a capture goes: to the app when it's complete, else to whoever asks the user first.
@MainActor
struct CaptureReceiver {
    let onCapture: @MainActor (CapturedDocument) -> Void
    let onIncomplete: @MainActor (IncompleteCapture) -> Void
}

/// How a capture reaches the app, apart from the views that present it.
enum DocumentCaptureDelivery {
    /// Whether the picker for `kind` is up for `request`; never the scanner where the device can't scan.
    @MainActor
    static func isPresenting(
        _ kind: DocumentCaptureRequest, for request: DocumentCaptureRequest?,
        canScan: Bool = DocumentCaptureRequest.canScan
    ) -> Bool {
        request == kind && (kind != .camera || canScan)
    }

    /// The request once the picker for `kind` says whether it is up: closing it clears the request, unless another
    /// capture has been asked for meanwhile.
    static func request(
        _ request: DocumentCaptureRequest?, presenting kind: DocumentCaptureRequest, isPresented: Bool
    ) -> DocumentCaptureRequest? {
        !isPresented && request == kind ? nil : request
    }

    /// What each chosen item holds, in order; nil for one that can't be loaded, so that it counts as unread.
    @MainActor
    static func contents<Item>(of items: [Item], load: @MainActor (Item) async throws -> Data?) async -> [Data?] {
        var contents: [Data?] = []
        for item in items {
            contents.append(try? await load(item))
        }
        return contents
    }

    /// Reads what was chosen off the main thread and hands it over once `host` presents nothing more: the picker
    /// has gone, so an alert or sheet can be presented next. With nothing chosen there is nothing to hand over.
    @MainActor
    static func deliver(
        to receiver: CaptureReceiver, after host: PresentationHost,
        waiting wait: PresentationWait = PresentationWait(), _ read: @escaping @Sendable () -> CaptureReading
    ) async {
        let reading = await Task.detached(priority: .userInitiated, operation: read).value
        guard reading.chosen > 0 else { return }
        await wait.untilClosed(host)
        if let incomplete = reading.incomplete {
            receiver.onIncomplete(incomplete)
        } else if let document = reading.document {
            receiver.onCapture(document)
        }
    }

    /// Hands the app a document the user keeps, once `host` presents nothing more: the alert that asked has gone.
    @MainActor
    static func hand(
        _ document: CapturedDocument, to onCapture: @MainActor (CapturedDocument) -> Void,
        after host: PresentationHost, waiting wait: PresentationWait = PresentationWait()
    ) async {
        await wait.untilClosed(host)
        onCapture(document)
    }
}
