#if os(iOS)
import Foundation
import Testing
import UIKit
@testable import TablesideShared

/// CI doesn't run these: it runs the kit's tests on the Mac only, and leaves out what is for iOS. Run them by hand
/// after a change to `ActualSizePrinter`: `scripts/test-ios-printer.sh <simulator's ID>`.
@MainActor @Suite struct ActualSizePrinterTests {
    private let paperSize = StandardPaper.a4.size

    @Test func thePanelStartsOnTheChosenPrinter() throws {
        let url = try #require(URL(string: "ipps://printer.example.com:631/ipp/print"))
        let info = ActualSizePrinter(paperSize: paperSize, printerURL: url).printInfo(title: "Map")
        #expect(info.printerID == url.absoluteString)
        #expect(info.jobName == "Map")
    }

    @Test func theJobIsTurnedForLandscapePaper() {
        let landscape = CGSize(width: paperSize.height, height: paperSize.width)
        #expect(ActualSizePrinter(paperSize: landscape).printInfo(title: "Sheet").orientation == .landscape)
        #expect(ActualSizePrinter(paperSize: paperSize).printInfo(title: "Sheet").orientation == .portrait)
    }

    @Test func thePrinterCanBeLeftOut() {
        #expect(ActualSizePrinter(paperSize: paperSize).printInfo(title: "Sheet").printerID == nil)
    }

    /// `bestPaper` picks A4 for a turned Letter page, so it has to be asked for the upright size.
    @Test func aTurnedPageGetsItsOwnPaper() {
        let papers = [StandardPaper.a4, .letter].map { MadeUpPaper(size: $0.size) }
        for paper in papers {
            let turned = CGSize(width: paper.size.height, height: paper.size.width)
            for size in [paper.size, turned] {
                for list in [papers, papers.reversed()] {
                    let chosen = PaperChooser(paperSize: size).printInteractionController(.shared, choosePaper: list)
                    #expect(chosen.paperSize == paper.size, "asked for \(size)")
                }
            }
        }
    }
}

/// Stands in for a printer's paper, which only a real printer lists.
private final class MadeUpPaper: UIPrintPaper {
    let size: CGSize

    init(size: CGSize) {
        self.size = size
    }

    override var paperSize: CGSize { size }
    override var printableRect: CGRect { CGRect(origin: .zero, size: size) }
}
#endif
