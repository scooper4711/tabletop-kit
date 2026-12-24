import CoreGraphics
import PDFKit
import PDFKitSafetyTestSupport
import Testing
@testable import ArtExtraction
import ArtExtractionTestSupport

@Suite struct PawnFaceTests {
    let destination = CGRect(x: 100, y: 200, width: 30, height: 60)

    @Test func fillsTheDestinationUpright() {
        let face = PawnFace(pageIndex: 0, rect: CGRect(x: 10, y: 20, width: 30, height: 60), rotation: 0)
        let transform = face.transform(into: destination)
        #expect(close(CGPoint(x: 10, y: 20).applying(transform), CGPoint(x: 100, y: 200)))
        #expect(close(CGPoint(x: 40, y: 80).applying(transform), CGPoint(x: 130, y: 260)))
    }

    @Test func turnsASidewaysHeadToTheTop() {
        // Head on the right: its middle must land at the top middle of the destination.
        let face = PawnFace(pageIndex: 0, rect: CGRect(x: 0, y: 0, width: 60, height: 30), rotation: 90)
        #expect(face.uprightSize == CGSize(width: 30, height: 60))
        #expect(close(CGPoint(x: 60, y: 15).applying(face.transform(into: destination)), CGPoint(x: 115, y: 260)))
    }

    @Test func flipsMirroredFacesLeftToRight() {
        let face = PawnFace(pageIndex: 0, rect: CGRect(x: 10, y: 20, width: 30, height: 60), rotation: 0)
        let mirrored = face.mirroredCopy()
        #expect(mirrored.mirrored && !mirrored.mirroredCopy().mirrored)
        #expect(close(CGPoint(x: 10, y: 50).applying(mirrored.transform(into: destination)), CGPoint(x: 130, y: 230)))
    }

    private func close(_ first: CGPoint, _ second: CGPoint) -> Bool {
        abs(first.x - second.x) < 0.001 && abs(first.y - second.y) < 0.001
    }
}

@Suite struct PawnLabelTests {
    @Test func takesTheLargestTextAsTheName() {
        let runs = [LabelRun(text: "B\n", fontSize: 4), LabelRun(text: "62\n", fontSize: 4.5),
                    LabelRun(text: "AEON, AXIOMITE ", fontSize: 8), LabelRun(text: "© 2019 PAIZO INC.", fontSize: 4)]
        #expect(PawnLabel.name(from: runs) == "Aeon, Axiomite")
    }

    @Test func joinsLinesAndRestoresCapitalization() {
        let runs = [LabelRun(text: "“MILKSOP” MORTON OF\nTHE SHARK-EATING ISLES", fontSize: 8)]
        #expect(PawnLabel.name(from: runs) == "“Milksop” Morton of the Shark-Eating Isles")
    }

    @Test func readsDoubledLabelsOnce() {
        #expect(PawnLabel.undoubled("ALGHOLLTHU, U ALGHOLLTHU, UGOTHOL GOTHOL") == "ALGHOLLTHU, UGOTHOL")
        #expect(PawnLabel.undoubled("ANGEL, BALISSE ANGEL, BALISSE") == "ANGEL, BALISSE")
        let doubled = [LabelRun(text: "ANGEL, BALISSE ANGEL, BALISSE", fontSize: 8)]
        #expect(PawnLabel.name(from: doubled) == "Angel, Balisse")
    }

    @Test func leavesOrdinaryNamesAlone() {
        #expect(PawnLabel.undoubled("MIMI MIMI") == "MIMI MIMI")
        #expect(PawnLabel.undoubled("GOBLIN WARRIOR") == "GOBLIN WARRIOR")
        // A picture PDFKit reads into the label's text is no part of the name.
        #expect(PDFKitLabelReader.withoutPictures("\u{FFFC}ANDROID\u{7} ABOLITIONIST\u{FFFC}")
            == "ANDROID ABOLITIONIST")
        #expect(PDFKitLabelReader.withoutPictures("\u{FFFC}").isEmpty)
        // Text that repeats a lot without being doubled throughout is rejected without trying every split.
        let repetitive = String(repeating: "A", count: 400) + "B"
        #expect(PawnLabel.undoubled(repetitive) == repetitive)
    }

    @Test func givesNoNameForEmptyLabels() {
        #expect(PawnLabel.name(from: []).isEmpty)
        #expect(PawnLabel.name(from: [LabelRun(text: "© 2019 PAIZO INC.", fontSize: 4)]).isEmpty)
    }
}

/// A name printed on two lines, which PDFKit reads with a line break in it (#282).
@Suite("A pawn's name on two lines") struct TwoLineLabelTests {
    private let large = CTFontCreateWithName("Helvetica" as CFString, 8, nil)

    private func name(of label: String, picture: String = "") -> String {
        let text = NSMutableAttributedString(string: label, attributes: [.font: large])
        let pictureFont = CTFontCreateWithName("Helvetica" as CFString, 120, nil)
        text.insert(NSAttributedString(string: picture, attributes: [.font: pictureFont]), at: 0)
        return PawnLabel.name(from: PDFKitLabelReader.runs(in: text))
    }

    @Test("The lines are joined with one space", arguments: ["SMALL\nDRAGON", "SMALL\rDRAGON", "SMALL\r\nDRAGON",
                                                             "SMALL \n DRAGON", "\nSMALL\nDRAGON\n",
                                                             "SMALL\u{2028}DRAGON"])
    func joinsLines(label: String) {
        #expect(name(of: label) == "Small Dragon")
    }

    @Test("A name of one word stays one word", arguments: ["SMALLDRAGON", "SMALLDRAGON\n", "SMALL\u{7}DRAGON"])
    func keepsOneWord(label: String) {
        #expect(name(of: label) == "Smalldragon")
    }

    @Test("A hyphen that ends a line joins its words without a space",
          arguments: ["HALF-\nORC", "HALF-\r\nORC", "HALF- \nORC", "HALF-ORC"])
    func keepsAHyphenatedWordTogether(label: String) {
        #expect(name(of: label) == "Half-Orc")
        #expect(name(of: label + "\nFIGHTER") == "Half-Orc Fighter")
    }

    @Test("A dash between spaces keeps them", arguments: ["ORC - FIGHTER", "ORC -\nFIGHTER"])
    func keepsTheSpacesOfADash(label: String) {
        #expect(name(of: label) == "Orc - Fighter")
    }

    @Test("A label read twice gives its name once")
    func readsADoubledLabelOnce() {
        #expect(name(of: "SHADE\nSPIRALSHADE\nSPIRAL") == "Shade Spiral")
    }

    @Test("A picture and the break after it are no part of the name", arguments: ["\u{FFFC}\n", "\u{FFFC}", "\n"])
    func leavesOutAPictureWithABreak(picture: String) {
        #expect(name(of: "SMALL\nDRAGON", picture: picture) == "Small Dragon")
    }

    @Test("The art keeps its key, so libraries with the joined name know it")
    func keepsTheKey() {
        let keys = [name(of: "SMALL\nDRAGON"), "Smalldragon"].map { name in
            ArtKey.keys(for: [ArtKeyInput(sourceID: "source", name: name, size: .medium,
                                          fingerprint: ArtFingerprint(imageDigests: ["ab"]),
                                          face: PawnFace(pageIndex: 0, rect: .zero, rotation: 0))])
        }
        #expect(keys[0] == keys[1])
    }
}

@Suite struct PDFKitLabelReaderTests {
    @Test func readsALabelWhoseTextPDFKitCannotReadAsNoText() {
        #expect(PDFKitLabelReader.runs(of: RaisingSelection(document: PDFDocument())).isEmpty)
    }

    @Test func namesAPawnWhoseLabelPDFKitReadsOnlyTheSecondTime() {
        let runs = PDFKitLabelReader.runs(of: OnceRaisingSelection(document: PDFDocument()))
        #expect(PawnLabel.name(from: runs) == "Goblin")
    }
}
