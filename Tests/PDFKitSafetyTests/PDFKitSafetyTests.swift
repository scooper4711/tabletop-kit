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

    @Test func readsASelectionWithoutTextAsEmptyText() throws {
        #expect(try PDFKitSafety.attributedString(of: PDFSelection(document: PDFDocument())).length == 0)
    }
}
