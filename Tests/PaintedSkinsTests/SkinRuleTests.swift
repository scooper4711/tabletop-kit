import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

@Suite("Which skin, and what its tables say")
struct SkinRuleTests {
    static let tables = [SkinTable.parchment, .starship]

    @Test("Painted gives the game's skin when its art is there, and flat otherwise",
          arguments: SkinStyle.allCases, SkinGame.allCases)
    func resolve(style: SkinStyle, game: SkinGame) {
        let skins: [SkinID] = [.parchment, .starship]
        for complete in [Set(skins), [.parchment], [.starship], []] {
            let mine: SkinID = game == .pathfinder ? .parchment : .starship
            let expected = style == .painted && complete.contains(mine) ? mine : .flat
            #expect(SkinID.resolve(SkinRequest(style: style, game: game, completeSkins: complete)) == expected)
        }
    }

    @Test("The setting's choices")
    func titles() {
        #expect(SkinStyle.allCases.map(\.title) == ["Painted", "Flat"])
        #expect(SkinStyle(rawValue: "painted")?.id == .painted)
    }

    @Test("Contrast of known pairs, in either order")
    func contrast() {
        #expect(abs(Contrast.ratio(0x000000, 0xFFFFFF) - 21) < 0.01)
        #expect(Contrast.ratio(0x336699, 0x336699) == 1)
        #expect(abs(Contrast.ratio(0x777777, 0xFFFFFF) - 4.48) < 0.01)
        #expect(Contrast.ratio(0x342010, 0xD3B486) == Contrast.ratio(0xD3B486, 0x342010))
    }

    @Test("Every ink is readable on its face", arguments: tables)
    func readable(table: SkinTable) {
        for (slot, face) in table.faces {
            #expect(face.leastContrast() >= Contrast.readable,
                    "\(table.id) \(slot.rawValue): \(face.leastContrast())")
        }
    }

    @Test("A disabled button on a painted bar reads: it takes the background's quiet ink, not the bar's",
          arguments: tables)
    func quietInkOnTheBar(table: SkinTable) throws {
        let ink = try #require(table.faces[.background]).ink.secondary
        let bar = try #require(table.faces[.bar]).ground
        #expect(Contrast.ratio(ink, bar) >= Contrast.readable, "\(table.id): \(Contrast.ratio(ink, bar))")
    }

    @Test("A tintable face is judged on its tint, another on its own color")
    func tintedContrast() throws {
        let chip = try #require(SkinTable.parchment.faces[.chip])
        #expect(chip.ground(.color(0xFFFFFF)) == 0xFFFFFF && chip.leastContrast(.color(0xFFFFFF)) == 1)
        let panel = try #require(SkinTable.parchment.faces[.panel])
        #expect(panel.ground(.color(0xFFFFFF)) == panel.ground)
    }

    @Test("A chosen banner's edge shows against the page outside it and the paper inside it")
    func chosenBannerEdge() throws {
        let faces = SkinTable.parchment.faces
        let page = try #require(faces[.background]).ground
        let paper = [try #require(faces[.bannerRow]).ground, try #require(faces[.bannerRowSelected]).ground]
        let lines = try #require(faces[.bannerRowSelected]).layers.compactMap { layer -> (HexColor, CGFloat)? in
            guard case .outline(let color, let thickness) = layer.paint else { return nil }
            #expect(layer.cut == .banner)
            return (color, thickness)
        }
        try #require(lines.count == 2)
        let (inner, outer) = (lines[0], lines[1])
        #expect(inner.1 > outer.1, "The later line is drawn on top, so it has to be the thinner one")
        #expect(Contrast.ratio(outer.0, page) >= 3)
        #expect(paper.allSatisfy { Contrast.ratio(inner.0, $0) >= 3 })
        #expect(Contrast.ratio(inner.0, outer.0) >= 3)
    }

    @Test("A face's color scheme is the one its ink needs")
    func colorScheme() {
        #expect(SkinTable.parchment.faces[.panel]?.colorScheme == .light)
        #expect(SkinTable.parchment.faces[.bar]?.colorScheme == .dark)
        #expect(SkinTable.starship.faces[.panel]?.colorScheme == .dark)
        #expect(SkinTable.starship.faces[.buttonPrimary]?.colorScheme == .light)
    }

    @Test("Both skins paint every shared slot; only Parchment's gauges have an edge")
    func slots() {
        let missing = Set(SkinTable.parchment.faces.keys).symmetricDifference(SkinTable.starship.faces.keys)
        #expect(missing == [.gaugeEdge])
        for look in SkinRowLook.allCases {
            for state in SkinRowState.allCases { #expect(SkinTable.starship.faces[look.slot(state)] != nil) }
        }
    }

    @Test("Starship draws its plates for banners; Parchment has both")
    func rowLooks() {
        for state in SkinRowState.allCases {
            let slots = SkinRowLook.allCases.map { $0.slot(state) }
            #expect(Set(slots).count == 2)
            #expect(SkinTable.starship.faces[slots[0]] == SkinTable.starship.faces[slots[1]])
            #expect(SkinTable.parchment.faces[slots[0]] != SkinTable.parchment.faces[slots[1]])
        }
    }

    @Test("A row's ink is readable on light and dark colors", arguments: tables, SkinRowLook.allCases)
    func rowInk(table: SkinTable, look: SkinRowLook) throws {
        for state in SkinRowState.allCases {
            let face = try #require(table.faces[look.slot(state)])
            for color in [0x101010, 0x3A2A1C, 0x2E4450, 0x5A1312, 0xE8DCC8, 0xF8F8F0] as [HexColor] {
                #expect(face.leastContrast(.color(color)) >= Contrast.readable, "\(look) \(state) \(color.value)")
            }
        }
    }

    @Test("A face without a readable ink takes the best")
    func bestInk() {
        var face = SkinFace([SkinLayer(.tinted("a", standard: 0x808080))], ground: 0x808080, ink: .only(0x909090))
        face.otherInks = [.only(0xA0A0A0), .only(0x787878)]
        #expect(face.ink(.color(0x808080)) == .only(0xA0A0A0))
        #expect(face.tinted(.color(0x202020)).ink == .only(0x909090))
        #expect(face.tinted(.color(0x202020)).ground == 0x202020)
    }

    @Test("A tint is judged as bright as its layer draws it")
    func shadedGround() {
        let face = SkinFace([SkinLayer(.tinted("a", standard: 0x808080)).shaded(by: 0.5)], ground: 0x404040,
                            ink: .only(0xFFFFFF))
        #expect(face.ground(.color(0x806040)) == 0x403020)
    }

    @Test("A color is scaled by channel, and brightened only short of white")
    func scaled() {
        #expect(HexColor(0x806040).scaled(by: 0.5) == 0x403020)
        #expect(HexColor(0x204060).scaled(by: 1.5) == 0x306090)
        #expect(HexColor(0xC8B898).scaled(by: 1.5).components.allSatisfy { $0 <= 0.91 })
        #expect(HexColor(0xF8F8F0).scaled(by: 1.5) == 0xF8F8F0 && HexColor(0x000000).scaled(by: 2) == 0x000000)
        #expect(HexColor(0x806040).scaled(by: -1) == 0x000000)
    }

    @Test("An outline has no piece, in either kind")
    func outlines() {
        for paint in [.outline(0x000000, thickness: 1), .tintedOutline(standard: 0x000000, thickness: 1)]
            as [SkinLayer.Paint] {
            #expect(SkinLayer(paint).piece == nil && SkinLayer(paint).shadingPiece == nil)
        }    }

    @Test("A panel neither shadows nor cuts what is in it, which may be a web view", arguments: tables)
    func panel(table: SkinTable) throws {
        let panel = try #require(table.faces[.panel])
        #expect(!panel.isTextShadowed && panel.shape == .rectangle && panel.front.isEmpty)
    }

    @Test("Only a bar's face runs on under the status bar or the home indicator", arguments: tables)
    func safeArea(table: SkinTable) {
        #expect(table.faces.filter(\.value.runsUnderSafeArea).map(\.key) == [.bar])
    }

    @Test("An app's own faces join a table and win over the shared ones")
    func adding() {
        let strip = SkinSlot(rawValue: "strip")
        let face = SkinFace([SkinLayer(.piece("strip"))], ground: 0x000000, ink: .only(0xFFFFFF))
        let table = SkinTable.parchment.adding([strip: face, .panel: face])
        #expect(table.faces[strip] == face && table.faces[.panel] == face && table.id == .parchment)
        #expect(table.faces[.bar] == SkinTable.parchment.faces[.bar] && table.pieces.contains("strip"))
    }
}
