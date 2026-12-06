import SwiftUI
import Testing
@testable import PaintedSkins

@Suite("Painted form sections")
struct SkinFormTests {
    @Test("A row's position follows from its index", arguments: [
        (0, 1, SkinFormRowPosition.only), (0, 3, .first), (1, 3, .middle), (2, 3, .last), (1, 2, .last)
    ])
    func position(index: Int, count: Int, expected: SkinFormRowPosition) {
        #expect(SkinFormRowPosition(index: index, count: count) == expected)
    }

    @Test("A row's face reaches out of sight past each side another row continues")
    func reach() {
        #expect(SkinFormRowPosition.only.reach(50) == (0, 0))
        #expect(SkinFormRowPosition.first.reach(50) == (0, 50))
        #expect(SkinFormRowPosition.middle.reach(50) == (50, 50))
        #expect(SkinFormRowPosition.last.reach(50) == (50, 0))
    }

    @Test("Rows hide their face's edges past the largest frame corner", arguments: SkinEdgeTests.tables)
    func hiddenPastCorners(table: SkinTable) {
        for edge in SkinEdge.allCases {
            let corner = table.faces[edge.slot]?.frame?.cornerSize.height ?? 0
            #expect(SkinFaceSlice.hidden > corner * 2)
        }
    }

    @Test("A section stands clear of the next by its frame's studs and reach, and by nothing else")
    func overhang() throws {
        let parchment = try #require(SkinTable.parchment.withAllGroups.faces[.section])
        let starship = try #require(SkinTable.starship.withAllGroups.faces[.section])
        let studded = try #require(parchment.frame), bracketed = try #require(starship.frame)
        #expect(parchment.overhang == studded.cornerSize.height / 2 + studded.reach && studded.cornerSize.height > 0)
        #expect(starship.overhang == bracketed.reach)
        let note = try #require(SkinTable.parchment.withAllGroups.faces[.panel])
        #expect(note.overhang == 0)
    }
}
