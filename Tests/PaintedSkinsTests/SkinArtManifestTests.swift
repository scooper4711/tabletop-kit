import ArtPieces
import Testing
@testable import PaintedSkins

@Suite("The shared pieces")
struct SkinArtManifestTests {
    @Test("Names are unique, and an app can't repeat one")
    func names() throws {
        #expect(Set(SkinArtManifest.pieces.map(\.name)).count == SkinArtManifest.pieces.count)
        let extra = ArtPiece(name: "icon", packPath: "icons/001.png")
        #expect(try SkinArtManifest.pieces(adding: [extra]) == SkinArtManifest.pieces + [extra])
        let repeated = ArtPiece(name: "parchment-panel", packPath: "icons/001.png")
        #expect(throws: SkinArtError.repeatedNames(["parchment-panel"])) {
            try SkinArtManifest.pieces(adding: [repeated])
        }
    }

    @Test("Every face names a piece, with the finish its layer draws", arguments: SkinRuleTests.tables)
    func pieces(table: SkinTable) {
        let finishes = Dictionary(uniqueKeysWithValues: SkinArtManifest.pieces.map { ($0.name, $0.finish) })
        for face in table.faces.values {
            for layer in face.layers + face.front {
                guard let name = layer.piece else { continue }
                #expect(finishes[name] == (layer.shadingPiece == nil ? .painted : .shading), "\(name)")
            }
        }
    }

    @Test("Every path has the form toolkit-artwork's sync.py reads")
    func paths() throws {
        let form = /[a-z0-9-]+\/[^"]+\.png/
        for piece in SkinArtManifest.pieces {
            #expect(try form.wholeMatch(in: piece.packPath) != nil, "\(piece.packPath)")
        }
    }
}
