import SwiftUI
import UniformTypeIdentifiers

extension View {
    /// Takes PDFs and pictures dropped here, as the sources allow, as one document: from Finder on the Mac, from
    /// Files beside the app on an iPad. A drop with no file the sources accept is refused; files it doesn't accept
    /// are left out of the document.
    public func documentDropTarget(
        sources: DocumentCaptureSources = .files, isTargeted: @escaping (Bool) -> Void = { _ in },
        onDrop: @escaping @MainActor (CapturedDocument) -> Void
    ) -> some View {
        dropDestination(for: URL.self) { urls, _ in
            sources.takeDrop(of: urls, onDrop: onDrop) != nil
        } isTargeted: { isTargeted($0) }
    }
}

extension DocumentCaptureSources {
    /// Takes the files it accepts and makes their document, handing it to `onDrop`; nil, taking nothing, when it
    /// accepts none of them. The task is returned so a test can wait for it.
    @discardableResult
    func takeDrop(
        of urls: [URL], onDrop: @escaping @MainActor (CapturedDocument) -> Void
    ) -> Task<Void, Never>? {
        let accepted = acceptedFiles(urls)
        guard !accepted.isEmpty else { return nil }
        return Task {
            await DocumentCaptureDelivery.deliver(to: onDrop, after: NothingPresented()) {
                DocumentPDF.document(from: accepted)
            }
        }
    }

    /// The files whose kind, from their name, the sources accept, in order.
    func acceptedFiles(_ urls: [URL]) -> [URL] {
        urls.filter { url in
            url.isFileURL && UTType(filenameExtension: url.pathExtension).map(accepts) == true
        }
    }
}
