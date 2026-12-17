import Testing
@testable import PaintedSkins

@Suite("A painted page's rules")
struct PaintedPageRuleTests {
    @Test("A page's skin is the environment's on a painted page, and none in Flat or where it is only inherited")
    func pageSkin() {
        let painted = Skin(table: .parchment, art: .none)
        #expect(PageSkin.resolve(painted, isOnPaintedPage: true) == painted)
        #expect(PageSkin.resolve(painted, isOnPaintedPage: false) == nil)
        #expect(PageSkin.resolve(.flat, isOnPaintedPage: true) == nil)
    }

    @Test("A form is painted everywhere, a list on iOS only")
    func platforms() {
        #expect(PaintedPageContent.form.isPainted(on: .iOS))
        #expect(PaintedPageContent.form.isPainted(on: .macOS))
        #expect(PaintedPageContent.list.isPainted(on: .iOS))
        #expect(!PaintedPageContent.list.isPainted(on: .macOS))
    }
}

#if os(macOS)
import ArtPieces
import SwiftUI

@MainActor
@Suite("A painted page")
struct PaintedPageTests {
    let components = SkinComponentTests()

    @Test("A view on a painted form's page or sheet reads the page's skin")
    func marked() throws {
        try withPageSkins { (skin: Skin) throws in
            #expect(try sees(skin) { $0.paintedPage().environment(\.skin, skin) })
            #expect(try sees(skin) { $0.paintedSheet().environment(\.skin, skin) })
        }
    }

    @Test("A Mac's painted list, and a view that only inherits the skin, read none")
    func unmarked() throws {
        try withPageSkins { (skin: Skin) throws in
            #expect(try sees(nil) { $0.paintedPage(.list).environment(\.skin, skin) })
            #expect(try sees(nil) { $0.paintedSheet(.list).environment(\.skin, skin) })
            #expect(try sees(nil) { $0.environment(\.skin, skin) })
        }
    }

    @Test("Flat, and a skin without section faces, leave the page as it is")
    func flat() throws {
        #expect(try sees(nil) { $0.paintedPage() })
        let bare = Skin(table: .starship, art: .none)
        #expect(try sees(nil) { $0.paintedPage().environment(\.skin, bare) })
    }

    @Test("A reader hands its content the page's skin")
    func reader() throws {
        try withPageSkins { (skin: Skin) throws in
            var found: [Skin?] = []
            let page = PageSkinReader { found.append($0); return Color.clear }.paintedPage().environment(\.skin, skin)
            _ = try components.draw(page, size: components.box)
            #expect(!found.isEmpty && found.allSatisfy { $0 == skin })
        }
    }

    @Test("Starship draws its line, in its palette's cyan")
    func line() throws {
        try withPageSkins { (skin: Skin) throws in
            guard let line = skin.palette?.line else { return }
            #expect(try components.difference(PaintedLine().environment(\.skin, skin), from: line) < 0.03)
        }
    }

    /// Whether a view inside sees the page's skin as expected, drawn in the wrapping the test gives it.
    func sees(_ expected: Skin?, _ wrap: (PageProbe) -> some View) throws -> Bool {
        var found: [Skin?] = []
        _ = try components.draw(wrap(PageProbe { found.append($0) }), size: components.box)
        return !found.isEmpty && found.allSatisfy { $0 == expected }
    }
}

/// Reads the page's skin as a painted page's helpers do.
struct PageProbe: View {
    @PageSkin var skin
    let found: (Skin?) -> Void

    var body: some View {
        found(skin)
        return Color.clear
    }
}

/// Each painted skin with every group's faces, as a painted page has them, on gray test art.
@MainActor
func withPageSkins(_ body: (Skin) throws -> Void) throws {
    let files = try TestArt()
    defer { files.remove() }
    let art = SkinArt(folder: files.folder)
    for table in SkinTable.painted { try body(Skin(table: table.withAllGroups, art: art)) }
}
#endif
