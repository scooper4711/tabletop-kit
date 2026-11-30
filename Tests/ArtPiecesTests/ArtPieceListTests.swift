import Foundation
import Testing
@testable import ArtPieces

@Suite("Colors and lists of pieces")
struct ArtPieceListTests {
    @Test("A color's components come from its hex value, and nothing above 24 bits counts")
    func components() {
        #expect(HexColor(0xFF0033).components == [1, 0, 0.2])
        #expect(HexColor(0xFF123456) == 0x123456)
    }

    @Test("A list gives a piece's name and path, and the rest is standard unless it says otherwise")
    func list() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pieces-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let json = #"""
        [{"name": "icon", "packPath": "icons/001.png"},
         {"name": "strip", "packPath": "gui/strip.png", "finish": "shading", "largestSide": 90}]
        """#
        try Data(json.utf8).write(to: url)
        #expect(try ArtPiece.list(at: url) == [
            ArtPiece(name: "icon", packPath: "icons/001.png"),
            ArtPiece(name: "strip", packPath: "gui/strip.png", finish: .shading, largestSide: 90)
        ])
    }
}
