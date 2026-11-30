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

    @Test("A tintable face is judged on its tint, another on its own color")
    func tintedContrast() throws {
        let chip = try #require(SkinTable.parchment.faces[.chip])
        #expect(chip.ground(.color(0xFFFFFF)) == 0xFFFFFF && chip.leastContrast(.color(0xFFFFFF)) == 1)
        let panel = try #require(SkinTable.parchment.faces[.panel])
        #expect(panel.ground(.color(0xFFFFFF)) == panel.ground)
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
        for state in SkinRowState.allCases { #expect(SkinTable.starship.faces[state.slot] != nil) }
    }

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
