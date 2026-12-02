import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

@Suite("Edges, and what hangs from them")
struct SkinEdgeTests {
    static let tables = SkinTable.painted.map(\.withAllGroups)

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
        #expect(SkinTable.allPieces.isSuperset(of: table.pieces))
    }

    @Test("Every kind of frame names its pieces, in both forms")
    func framePieces() {
        let rails = SkinFrame.Edge.rails("r", isUpright: true, thickness: 9)
        let line = SkinFrame.Edge.outline(0, thickness: 1)
        let ring = SkinFrame(edge: .ring(SkinLayer(.piece("a"))), narrowEdge: rails)
        #expect(ring.with(.each(["b", "c"]), size: .zero).pieces == ["a", "r", "b", "c"])
        #expect(SkinFrame(edge: rails, narrowEdge: line).with(.studsInside("s"), size: .zero).pieces == ["r", "s"])
        #expect(SkinFrame(edge: line, narrowEdge: .none).with(.mirrored("m"), size: .zero).pieces == ["m"])
        #expect(SkinFrame(edge: .none, narrowEdge: line).pieces.isEmpty)
    }

    @Test("A narrow panel has a whole outline, within its view and without corners", arguments: tables)
    func narrowForm(table: SkinTable) throws {
        for edge in [SkinEdge.subject, .section] {
            let face = try #require(table.faces[edge.slot])
            let frame = try #require(face.frame)
            #expect(frame.form(forWidth: SkinFrame.narrowWidth) == frame)
            let narrow = frame.form(forWidth: SkinFrame.narrowWidth - 1)
            #expect(narrow.edge != .none && narrow.corners == .none && narrow.reach == 0)
            #expect(face.edgeInset(forWidth: 300) < face.edgeInset(forWidth: 900))
        }
    }

    @Test("Narrow, the three edges still differ", arguments: tables)
    func narrowEdgesDiffer(table: SkinTable) throws {
        let edges = try SkinEdge.allCases.map { try #require(table.faces[$0.slot]).frame?.narrowEdge }
        #expect(edges[0] != edges[1] && edges[2] == nil)
    }

    @Test("A stud is centered where the rails cross, or stays inside them")
    func studs() {
        let frame = SkinFrame(edge: .rails("r", isUpright: true, thickness: 9), narrowEdge: .none)
        let size = CGSize(width: 17, height: 15)
        #expect(frame.with(.studs("s"), size: size).studOffset == CGSize(width: -4, height: -3))
        #expect(frame.with(.studsInside("s"), size: size).studOffset == .zero)
    }

    @Test("Corners know their place")
    func corners() {
        #expect(SkinCorner.allCases.map(\.alignment) == [.topLeading, .topTrailing, .bottomLeading, .bottomTrailing])
    }

    @MainActor @Test("What hangs draws in both skins, and is the app's own without art", arguments: SkinGame.allCases)
    func hanging(game: SkinGame) throws {
        let art = try TestArt()
        defer { art.remove() }
        let skin = SkinCatalog(tables: Self.tables).skin(.painted, for: game, art: SkinArt(folder: art.folder))
        #expect(skin.id != .flat)
        let words = SkinStandingWords(number: "14", name: "Envoy's Alliance")
        for skin in [skin, .flat] {
            let view = VStack {
                SkinLevel(5) { Text("5") }
                SkinStanding(words, position: 0) { Circle() } flat: { Text("14") }
                SkinStanding(.init(number: "1", name: "x"), position: 1) { Circle() } flat: { Text("1") }
                ForEach(SkinEdge.allCases, id: \.self) { edge in
                    Text("x").padding(40).skinEdgePadding(edge).skinEdge(edge) { $0.border(.red) }
                }
            }
            #expect(ImageRenderer(content: view.environment(\.skin, skin)).cgImage != nil)
        }
    }

    @MainActor @Test("A standing takes the width offered, up to its banner's, at the banner's proportions",
                     arguments: [
        (ProposedViewSize(width: 60, height: nil), 88.0), (ProposedViewSize(width: 100, height: nil), 100),
        (ProposedViewSize(width: 118, height: nil), 118), (ProposedViewSize(width: 300, height: nil), 118),
        (.unspecified, 118), (ProposedViewSize(width: nil, height: 300), 118)])
    func standingWidth(offered: ProposedViewSize, width: Double) throws {
        let art = try TestArt()
        defer { art.remove() }
        let words = SkinStandingWords(number: "14", name: "Envoy's Alliance", status: "Admired")
        let standing = SkinStanding(words, position: 0) { Circle() } flat: { Text("14") }
        let skin = Skin(table: Self.tables[0], art: SkinArt(folder: art.folder))
        for type in [DynamicTypeSize.large, .accessibility5] {
            let view = standing.environment(\.skin, skin).dynamicTypeSize(type)
            let renderer = ImageRenderer(content: view)
            renderer.proposedSize = offered
            let image = try #require(renderer.cgImage)
            #expect(abs(Double(image.width) - width) <= 1 && abs(Double(image.height) - width * 142 / 118) <= 1)
        }
    }

    /// A tester's iPhone showed faction names over the banner's border and in its point (chronicle-keeper build 261).
    @Test("A banner's words stay on its cloth, above its point; a plate centers them on the whole face")
    func standingWordsArea() throws {
        let cloth = CGRect(x: 22, y: 12, width: 73, height: 92)
        for slot in [SkinSlot.standing, .standingAlternate] {
            let banner = try #require(SkinTable.parchment.adding(.standings).faces[slot])
            #expect(cloth.contains(try #require(banner.wordsArea)))
            let plate = try #require(SkinTable.starship.adding(.standings).faces[slot])
            #expect(plate.wordsArea == nil)
        }
    }
}
