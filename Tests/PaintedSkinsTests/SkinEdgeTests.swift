import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

@Suite("Edges, and what hangs from them")
struct SkinEdgeTests {
    static let tables = [SkinTable.parchment, .starship]

    @Test("The three edges differ in every skin", arguments: tables)
    func edgesDiffer(table: SkinTable) throws {
        let faces = try SkinEdge.allCases.map { try #require(table.faces[$0.slot]) }
        #expect(faces[0] != faces[1] && faces[1] != faces[2] && faces[0] != faces[2])
        #expect(faces[0].frame != nil && faces[1].frame != nil && faces[2].frame == nil)
    }

    @Test("An edge neither shadows nor cuts what is in it, which may be a web view", arguments: tables)
    func edgesLeaveTheirContentAlone(table: SkinTable) throws {
        for edge in SkinEdge.allCases {
            let face = try #require(table.faces[edge.slot])
            #expect(!face.isTextShadowed && face.shape == .rectangle && face.front.isEmpty)
        }
    }

    @Test("A frame's pieces count toward a skin's completeness", arguments: tables)
    func framesNeedTheirPieces(table: SkinTable) throws {
        let frame = try #require(table.faces[.section]?.frame)
        #expect(!frame.pieces.isEmpty && table.pieces.isSuperset(of: frame.pieces))
        let names = Set(SkinArtManifest.pieces.map(\.name))
        #expect(names.isSuperset(of: table.pieces))
    }

    @Test("Every kind of frame names its pieces")
    func framePieces() {
        let ring = SkinFrame(edge: .ring(SkinLayer(.piece("a"))), corners: .each(["b", "c"]))
        #expect(ring.pieces == ["a", "b", "c"])
        #expect(SkinFrame(edge: .rails("r", isUpright: true, thickness: 1), corners: .studs("s")).pieces == ["r", "s"])
        #expect(SkinFrame(edge: .line(SkinLayer(.line(0, thickness: 1))), corners: .mirrored("m")).pieces == ["m"])
        #expect(SkinFrame(edge: .line(SkinLayer(.line(0, thickness: 1)))).pieces.isEmpty)
    }

    @Test("Corners know their place")
    func corners() {
        #expect(SkinCorner.allCases.map(\.alignment) == [.topLeading, .topTrailing, .bottomLeading, .bottomTrailing])
    }

    @MainActor @Test("What hangs draws in both skins, and is the app's own without art", arguments: SkinGame.allCases)
    func hanging(game: SkinGame) throws {
        let art = try TestArt()
        defer { art.remove() }
        let skin = SkinCatalog().skin(.painted, for: game, art: SkinArt(folder: art.folder))
        #expect(skin.id != .flat)
        let words = SkinStandingWords(number: "14", name: "Envoy's Alliance")
        for skin in [skin, .flat] {
            let view = VStack {
                SkinLevel(5) { Text("5") }
                SkinStanding(words, position: 0) { Circle() } flat: { Text("14") }
                SkinStanding(.init(number: "1", name: "x"), position: 1) { Circle() } flat: { Text("1") }
                ForEach(SkinEdge.allCases, id: \.self) { edge in
                    Text("x").padding(40).skinEdge(edge) { $0.border(.red) }
                }
            }
            #expect(ImageRenderer(content: view.environment(\.skin, skin)).cgImage != nil)
        }
    }
}
