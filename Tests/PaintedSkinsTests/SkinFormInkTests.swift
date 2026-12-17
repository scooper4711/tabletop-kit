#if os(macOS)
import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

/// The ink of a row that is itself an ink-reading view (tabletop-kit#196). A form runs such a row's body on the
/// form's own ground, before the section's face is around it.
@MainActor
@Suite("A painted form's ink")
struct SkinFormInkTests {
    let components = SkinComponentTests()
    /// Colors no skin has, so a row drawn in one of them read this face's ink.
    static let marked = SkinInk(primary: 0x00FF00, secondary: 0xFF00FF, accent: 0x00FFFF)

    @Test("On the Mac, a row that is itself quiet or accent text is drawn in its section's ink")
    func bareRows() throws {
        try withMarkedSection { (skin: Skin, _: SkinFace) throws in
            let background = try #require(skin.face(.background))
            let form = Form {
                Section {
                    Rectangle().frame(height: 40).quiet()
                    Rectangle().frame(height: 40).skinInk(.accent) { $0 }
                } header: {
                    Rectangle().frame(height: 12).quiet()
                }
            }
            .formStyle(.grouped).skinForm(.section).environment(\.skin, skin)
            let picture = try components.display(form, size: CGSize(width: 420, height: 260))
            #expect(try height(of: Self.marked.secondary, in: picture) >= 30)
            #expect(try height(of: Self.marked.accent, in: picture) >= 30)
            // The header lies on the background, and keeps its ink.
            #expect(try height(of: background.ink.secondary, in: picture) >= 8)
        }
    }

    @Test("Rows taken apart before each gets its face's ink, as an iPad section's can be, are drawn in that ink")
    func rowsTakenApart() throws {
        try withMarkedSection { (skin: Skin, section: SkinFace) throws in
            let rows = VStack(spacing: 0) {
                Group(subviews: Rectangle().quiet()) { rows in
                    ForEach(rows) { $0.modifier(SkinInked(face: section)) }
                }
            }
            .skinInk(on: .background).environment(\.skin, skin)
            #expect(try components.difference(rows, from: Self.marked.secondary) < 0.03)
        }
    }

    @Test("A role's ink is the one where the view is drawn, and the one asked for where no face is")
    func roleInk() {
        let asked = SkinInk(primary: 0x101010, secondary: 0x202020, accent: 0x303030)
        var onFace = EnvironmentValues()
        onFace.skinInk = Self.marked
        for role in SkinInkRole.allCases {
            let style = SkinRoleInk(role: role, asked: asked)
            #expect(style.resolve(in: onFace) == Self.marked[role].color)
            #expect(style.resolve(in: EnvironmentValues()) == asked[role].color)
        }
    }

    /// Each skin with every group, its section's face in the marked ink.
    private func withMarkedSection(_ body: (Skin, SkinFace) throws -> Void) throws {
        try components.withSkins { (shared: Skin) throws in
            var section = try #require(shared.table.withAllGroups.faces[.section])
            section.ink = Self.marked
            try body(Skin(table: shared.table.withAllGroups.adding([.section: section]), art: shared.art), section)
        }
    }

    /// How many pixels of a picture's middle column are a color.
    private func height(of color: HexColor, in picture: NSBitmapImageRep) throws -> Int {
        try (0..<picture.pixelsHigh).count { row in
            let point = CGPoint(x: 0.5, y: (CGFloat(row) + 0.5) / CGFloat(picture.pixelsHigh))
            return try components.difference(picture, at: point, from: color) < 0.03
        }
    }
}
#endif
