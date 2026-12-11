import PDFKit
import SwiftUI

/// A captured document's pages, fitted to the view's width and zoomed by pinching or scrolling, on iPad and Mac.
@MainActor
public struct DocumentPageView {
    let pdf: Data

    public init(pdf: Data) {
        self.pdf = pdf
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    /// The data the view shows, so it is read again only when it changes.
    public final class Coordinator {
        var shown: Data?
    }

    func makePDFView() -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        return view
    }

    func show(in view: PDFView, coordinator: Coordinator) {
        guard coordinator.shown != pdf else { return }
        coordinator.shown = pdf
        view.document = PDFDocument(data: pdf)
    }
}

#if os(iOS)
extension DocumentPageView: UIViewRepresentable {
    public func makeUIView(context: Context) -> PDFView {
        let view = makePDFView()
        show(in: view, coordinator: context.coordinator)
        return view
    }

    public func updateUIView(_ view: PDFView, context: Context) {
        show(in: view, coordinator: context.coordinator)
    }
}
#else
extension DocumentPageView: NSViewRepresentable {
    public func makeNSView(context: Context) -> PDFView {
        let view = makePDFView()
        show(in: view, coordinator: context.coordinator)
        return view
    }

    public func updateNSView(_ view: PDFView, context: Context) {
        show(in: view, coordinator: context.coordinator)
    }
}
#endif
