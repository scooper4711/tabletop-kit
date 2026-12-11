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
            let accepted = sources.acceptedFiles(urls)
            guard !accepted.isEmpty else { return false }
            Task {
                let made = Task.detached(priority: .userInitiated) { DocumentPDF.document(from: accepted) }
                if let document = await made.value { onDrop(document) }
            }
            return true
        } isTargeted: { isTargeted($0) }
    }
}

extension DocumentCaptureSources {
    /// The files whose kind, from their name, the sources accept, in order.
    func acceptedFiles(_ urls: [URL]) -> [URL] {
        urls.filter { url in
            url.isFileURL && UTType(filenameExtension: url.pathExtension).map(accepts) == true
        }
    }
}
