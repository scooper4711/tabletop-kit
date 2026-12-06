import SwiftUI
import Testing
@testable import PaintedSkins

@Suite("Painted form sections")
struct SkinFormTests {
    static func place(_ index: Int, of count: Int) -> SkinFormRowPlace {
        SkinFormRowPlace(section: "details", index: index, count: count)
    }

    @Test("Every row draws the same face: the whole section, moved up by the rows above it")
    func spans() {
        var section = SkinSectionHeights()
        for (index, height) in [40, 90, 60, 150].enumerated() { section.record(CGFloat(height), at: index) }
        let spans = (0..<4).map { section.span(of: Self.place($0, of: 4), height: section.heights[$0] ?? 0) }
        #expect(spans.map(\.offset) == [0, 40, 130, 190])
        #expect(Set(spans.map(\.total)) == [340])
    }

    @Test("A row not laid out yet counts as the others' average, and the row's own height is the one it has now")
    func estimates() {
        var section = SkinSectionHeights()
        section.record(40, at: 0)
        section.record(999, at: 2)
        #expect(section.span(of: Self.place(2, of: 4), height: 80) == SkinFaceSpan(offset: 100, total: 240))
    }

    @Test("Rows past the section's count, left from before a removal, count for nothing")
    func removedRows() {
        var section = SkinSectionHeights()
        for index in 0..<3 { section.record(50, at: index) }
        section.record(500, at: 5)
        #expect(section.span(of: Self.place(1, of: 3), height: 50) == SkinFaceSpan(offset: 50, total: 150))
    }

    @Test("A section's only row shows the whole face")
    func onlyRow() {
        #expect(SkinSectionHeights().span(of: Self.place(0, of: 1), height: 44) == SkinFaceSpan(offset: 0, total: 44))
    }

    @MainActor @Test("A form keeps each section's heights apart")
    func layoutKeepsSectionsApart() {
        let layout = SkinFormLayout()
        layout.record(40, for: Self.place(0, of: 2))
        layout.record(60, for: SkinFormRowPlace(section: "budget", index: 0, count: 2))
        #expect(layout.span(of: Self.place(1, of: 2), height: 30) == SkinFaceSpan(offset: 40, total: 70))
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
