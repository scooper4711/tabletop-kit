#if os(iOS)
import Foundation
import Testing
import UIKit
@testable import TablesideShared

/// CI doesn't run these: it runs the kit's tests on the Mac only, and leaves out what is for iOS. Run them by hand on a
/// simulator after a change to `ActualSizePrinter`.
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
}
#endif
