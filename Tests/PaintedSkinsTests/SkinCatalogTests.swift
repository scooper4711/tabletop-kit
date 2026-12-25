import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

@MainActor
@Suite("Whether a skin's art is complete")
struct SkinCatalogTests {
    @Test("With every shared piece, both skins can be used")
    func complete() throws {
        let files = try TestArt()
        defer { files.remove() }
        let art = SkinArt(folder: files.folder)
        #expect(SkinCatalog().completeSkins(in: art) == [.parchment, .starship])
        #expect(SkinCatalog().skin(.painted, for: .starfinder, art: art).id == .starship)
        #expect(SkinCatalog().skin(.flat, for: .starfinder, art: art) == .flat)
    }

    @Test("A skin that lacks a piece is flat, and the other isn't")
    func perSkin() throws {
        let files = try TestArt(SkinTable.parchment.pieces)
        defer { files.remove() }
        let art = SkinArt(folder: files.folder)
        #expect(SkinCatalog().completeSkins(in: art) == [.parchment])
        #expect(SkinCatalog().skin(.painted, for: .starfinder, art: art) == .flat)
        #expect(SkinCatalog().skin(.painted, for: .pathfinder, art: art).id == .parchment)
    }

    @Test("An app's missing extra piece, or its own face's, only matters to that app")
    func perApp() throws {
        let files = try TestArt()
        defer { files.remove() }
        let art = SkinArt(folder: files.folder)
        let strip = SkinFace([SkinLayer(.piece("strip"))], ground: 0x000000, ink: .only(0xFFFFFF))
        let own = SkinTable.parchment.adding([SkinSlot(rawValue: "strip"): strip])
        #expect(SkinCatalog(extraPieces: ["icon"]).completeSkins(in: art).isEmpty)
        #expect(SkinCatalog(tables: [own, .starship]).completeSkins(in: art) == [.starship])
        #expect(SkinCatalog().completeSkins(in: art) == [.parchment, .starship])
        try files.add("icon")
        #expect(SkinCatalog(extraPieces: ["icon"]).hasArt(for: .parchment, in: SkinArt(folder: files.folder)))
    }

    @Test("An extra piece of one skin doesn't matter to the other")
    func extrasBySkin() throws {
        let files = try TestArt()
        defer { files.remove() }
        let catalog = SkinCatalog(extraPiecesBySkin: [.starship: ["badge"]])
        #expect(catalog.completeSkins(in: SkinArt(folder: files.folder)) == [.parchment])
    }

    @Test("Without art there is only flat")
    func none() {
        #expect(SkinCatalog().completeSkins(in: .none).isEmpty && SkinArt.none.image("parchment-bar") == nil)
        #expect(!SkinCatalog().hasArt(for: .flat, in: .none))
        #expect(SkinArt.none.piece("parchment-bar", tinted: 0x123456) == nil)
    }

    @Test("A piece is decoded once, and tinted once per color")
    func keeps() throws {
        let files = try TestArt(["plate"])
        defer { files.remove() }
        let art = SkinArt(folder: files.folder)
        #expect(art.hasPiece("plate") && art.hasPiece("plate") && art.image("plate", scale: 2) != nil)
        #expect(art.piece("plate") === art.piece("plate"))
        let red = art.piece("plate", tinted: 0xFF0000)
        // The system may empty the cache between two calls when memory runs low, so one pair of the same is enough.
        let isKept = (0..<20).contains { _ in
            art.piece("plate", tinted: 0xFF0000) === art.piece("plate", tinted: 0xFF0000)
        }
        #expect(red != nil && isKept)
        #expect(red !== art.piece("plate", tinted: 0x00FF00))
    }

    @Test("Skins are equal when their tables and art are, and a view is flat unless told otherwise")
    func equality() {
        let art = SkinArt.none
        #expect(Skin(table: .parchment, art: art) == Skin(table: .parchment, art: art))
        #expect(Skin(table: .parchment, art: art) != Skin(table: .starship, art: art))
        #expect(EnvironmentValues().skin == .flat && EnvironmentValues().skinInk == nil)
    }
}
