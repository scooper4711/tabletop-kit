import Foundation
import PDFKit
import PDFKitSafety
import PDFKitSafetyTestSupport
import Testing

@Suite struct PDFKitSafetyTests {
    @Test func turnsARaisedExceptionIntoAnErrorWithItsNameAndReason() {
        let error = #expect(throws: NSError.self) {
            try PDFKitSafety.attributedString(of: RaisingSelection(document: PDFDocument()))
        }
        #expect(error?.domain == PDFKitSafety.errorDomain)
        let name = error?.userInfo[PDFKitSafety.exceptionNameKey] as? String
        #expect(name == NSExceptionName.invalidArgumentException.rawValue)
        #expect(error?.localizedDescription.contains("object cannot be nil (key: NSFont)") == true)
    }

    @Test func readsTheTextOnceMoreWhenPDFKitRaisesAnException() throws {
        let selection = OnceRaisingSelection(document: PDFDocument())
        #expect(try PDFKitSafety.attributedString(of: selection).string == "GOBLIN")
        #expect(selection.readCount == 2)
        #expect(try PDFKitSafety.attributedString(of: selection).string == "GOBLIN")
        #expect(selection.readCount == 3)
    }

    @Test func namesAnExceptionWithoutANameUnknown() {
        let error = #expect(throws: NSError.self) {
            try PDFKitSafety.attributedString(of: NamelessRaisingSelection(document: PDFDocument()))
        }
        #expect(error?.userInfo[PDFKitSafety.exceptionNameKey] as? String == "unknown")
        #expect(error?.localizedDescription.contains("PDFKit raised unknown") == true)
        #expect(error?.localizedDescription.contains("no reason given") == true)
    }

    @Test func readsASelectionWithoutTextAsEmptyText() throws {
        #expect(try PDFKitSafety.attributedString(of: PDFSelection(document: PDFDocument())).length == 0)
    }
}
