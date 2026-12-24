#if os(iOS)
import UIKit

/// Prints a PDF on the iPad and iPhone exactly as laid out. Handing the PDF to the print panel as a printing item would
/// scale each page to the printer's printable area; this draws every page at the paper's origin at 100% instead, and
/// asks the printer for the paper the pages were laid out for.
@MainActor
public struct ActualSizePrinter {
    private let paperSize: CGSize
    private let printerURL: URL?

    /// - Parameters:
    ///   - paperSize: The paper the pages were laid out for, in points; wider than high for landscape pages.
    ///   - printerURL: The printer the print panel starts on; nil leaves that to the system.
    public init(paperSize: CGSize, printerURL: URL? = nil) {
        self.paperSize = paperSize
        self.printerURL = printerURL
    }

    /// Shows the print panel for the PDF in `data`.
    /// - Throws: `ActualSizePrintError` when that can't be read; the panel doesn't appear then.
    public func print(_ data: Data, title: String) throws {
        let document = try ActualSizePage.document(in: data, title: title)
        let controller = UIPrintInteractionController.shared
        let delegate = PaperChooser(paperSize: paperSize)
        controller.printInfo = printInfo(title: title)
        controller.printPageRenderer = ActualSizeRenderer(document: document)
        controller.delegate = delegate
        controller.present(animated: true) { _, _, _ in
            withExtendedLifetime(delegate) {
                // The controller holds its delegate weakly; this keeps it until the print panel is done.
            }
        }
    }

    func printInfo(title: String) -> UIPrintInfo {
        let info = UIPrintInfo.printInfo()
        info.jobName = title
        info.outputType = .general
        info.orientation = ActualSizePage.isLandscape(paperSize) ? .landscape : .portrait
        info.printerID = printerURL?.absoluteString
        return info
    }
}

/// Asks the printer for the paper the pages were laid out for, or the closest it has.
private final class PaperChooser: NSObject, UIPrintInteractionControllerDelegate {
    let paperSize: CGSize

    init(paperSize: CGSize) {
        self.paperSize = paperSize
    }

    func printInteractionController(_: UIPrintInteractionController,
                                    choosePaper paperList: [UIPrintPaper]) -> UIPrintPaper {
        UIPrintPaper.bestPaper(forPageSize: ActualSizePage.uprightSize(paperSize), withPapersFrom: paperList)
    }
}

/// Draws each page of the PDF at the paper's top left corner, at 100%.
final class ActualSizeRenderer: UIPrintPageRenderer {
    private let document: CGPDFDocument

    init(document: CGPDFDocument) {
        self.document = document
    }

    override var numberOfPages: Int { document.numberOfPages }

    override func drawPage(at pageIndex: Int, in _: CGRect) {
        guard let page = document.page(at: pageIndex + 1), let context = UIGraphicsGetCurrentContext() else { return }
        ActualSizePage.draw(page, in: context, paper: paperRect)
    }
}
#endif
