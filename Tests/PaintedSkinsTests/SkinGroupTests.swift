import ArtPieces
import Foundation
import Testing
@testable import PaintedSkins

@Suite("Groups an app opts into")
struct SkinGroupTests {
    @Test("The shared tables have no group's faces and need none of its art", arguments: SkinTable.painted)
    func optIn(table: SkinTable) {
        for group in SkinGroup.allCases {
            let faces = group.faces(of: table.id)
            #expect(!faces.isEmpty && Set(faces.keys).isDisjoint(with: table.faces.keys))
            #expect(table.pieces.isDisjoint(with: group.pieces.map(\.name)))
            #expect(group.faces(of: .flat).isEmpty)
        }
    }

    @Test("A group's faces draw only its own pieces and the shared ones", arguments: SkinGroup.allCases)
    func pieces(group: SkinGroup) {
        let known = Set((SkinArtManifest.pieces + group.pieces).map(\.name))
        for table in SkinTable.painted {
            #expect(known.isSuperset(of: table.adding(group).pieces))
            #expect(Set(group.faces(of: table.id).keys) == Set(group.faces(of: .parchment).keys))
        }
        let used = SkinTable.painted.reduce(into: Set<String>()) { $0.formUnion($1.adding(group).pieces) }
        #expect(used.isSuperset(of: group.pieces.map(\.name)))
    }

    @Test("Every name is one piece, and a piece drawn by its shading is imported that way")
    func names() {
        let all = SkinArtManifest.pieces + SkinGroup.allCases.flatMap(\.pieces)
        #expect(Set(all.map(\.name)).count == all.count)
        let finishes = Dictionary(all.map { ($0.name, $0.finish) }) { first, _ in first }
        for group in SkinGroup.allCases {
            for id in [SkinID.parchment, .starship] {
                for face in group.faces(of: id).values {
                    for name in face.layers.compactMap(\.shadingPiece) { #expect(finishes[name] == .shading) }
                }
            }
        }
    }

    @Test("Text is readable on every group's faces", arguments: SkinTable.painted.map(\.withAllGroups))
    func contrast(table: SkinTable) {
        for (slot, face) in table.faces {
            #expect(face.leastContrast() >= Contrast.readable, "\(slot.rawValue)")
        }
    }

    @Test("An import takes the groups asked for")
    func manifest() throws {
        #expect(try SkinArtManifest.pieces(adding: []) == SkinArtManifest.pieces)
        let some = try SkinArtManifest.pieces(groups: [.levels], adding: [])
        #expect(some == SkinArtManifest.pieces + SkinGroup.levels.pieces)
    }

    @MainActor @Test("An app without a group stays painted without its art; one with it learns what is missing")
    func missing() throws {
        let files = try TestArt(SkinArtManifest.pieces.map(\.name))
        defer { files.remove() }
        let art = SkinArt(folder: files.folder)
        #expect(SkinCatalog().missingPieces(for: .parchment, in: art).isEmpty)
        let catalog = SkinCatalog(tables: [.parchment.adding(.levels), .starship])
        #expect(catalog.missingPieces(for: .parchment, in: art) == ["parchment-pennant"])
        #expect(!catalog.hasArt(for: .parchment, in: art) && catalog.hasArt(for: .starship, in: art))
        #expect(catalog.missingPieces(for: .flat, in: art).isEmpty)
    }
}

extension SkinGroupTests {
    @MainActor @Test("A skin lacks its own extras, and not the other skin's")
    func extrasBySkin() throws {
        let files = try TestArt(SkinArtManifest.pieces.map(\.name))
        defer { files.remove() }
        let art = SkinArt(folder: files.folder)
        let catalog = SkinCatalog(extraPiecesBySkin: [.starship: ["star"]])
        #expect(catalog.missingPieces(for: .starship, in: art) == ["star"])
        #expect(!catalog.hasArt(for: .starship, in: art) && catalog.hasArt(for: .parchment, in: art))
    }
}
