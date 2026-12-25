#if os(iOS)
import SwiftUI
import VisionKit

/// The system document scanner, wrapped for SwiftUI (moved from Chronicle Keeper). It finds the paper's edges and
/// straightens it, and before handing the pages over lets the user check each one, rotate or crop it, or scan it
/// again. Hands over the document of the pages, or nothing when the user cancels; it closes itself either way.
public struct DocumentScanner: UIViewControllerRepresentable {
    let scanned: @MainActor (CapturedDocument) -> Void
    @Environment(\.dismiss) private var dismiss

    public init(scanned: @escaping @MainActor (CapturedDocument) -> Void) {
        self.scanned = scanned
    }

    /// False on the Simulator and on devices without a camera.
    public static var isAvailable: Bool { VNDocumentCameraViewController.isSupported }

    public func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = context.coordinator
        return scanner
    }

    public func updateUIViewController(_: VNDocumentCameraViewController, context _: Context) {
        // The scanner keeps no state that SwiftUI could change.
    }

    public func makeCoordinator() -> Coordinator { Coordinator(self) }

    /// VisionKit calls its delegate on the main thread but doesn't say so, hence `@preconcurrency`.
    @MainActor
    public final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        let parent: DocumentScanner

        init(_ parent: DocumentScanner) { self.parent = parent }

        public func documentCameraViewController(
            _: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
        ) {
            // Each page takes tens of megabytes while it's drawn: let go of it before the next.
            let pages = (0..<scan.pageCount).compactMap { index in
                autoreleasepool { scan.imageOfPage(at: index).uprightJPEG }
            }
            if let pdf = DocumentPDF.data(jpegPages: pages), let document = DocumentPDF.capturedDocument(pdf: pdf) {
                parent.scanned(document)
            }
            parent.dismiss()
        }

        public func documentCameraViewControllerDidCancel(_: VNDocumentCameraViewController) {
            parent.dismiss()
        }

        public func documentCameraViewController(
            _: VNDocumentCameraViewController, didFailWithError _: Error
        ) {
            parent.dismiss()
        }
    }
}

extension UIImage {
    /// The picture as the user saw it, as a JPEG whose pixels are the right way up (drawing it applies its
    /// orientation, which a PDF would otherwise ignore and show the page sideways), its longer side at most
    /// `UprightPicture.maximumPixelSide` pixels.
    var uprightJPEG: Data? {
        let pixelWidth = size.width * scale
        let pixelHeight = size.height * scale
        let longerSide = max(pixelWidth, pixelHeight)
        guard longerSide > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = min(scale, scale * CGFloat(UprightPicture.maximumPixelSide) / longerSide)
        let upright = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
        return upright.jpegData(compressionQuality: UprightPicture.compressionQuality)
    }
}
#endif
