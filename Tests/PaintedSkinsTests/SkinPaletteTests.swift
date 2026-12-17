import ArtPieces
import Testing
@testable import PaintedSkins

/// A painted page's own colors read on the faces they are used on (R5a.5: 4.5 to 1).
@Suite("A skin's palette")
struct SkinPaletteTests {
    /// A palette with its skin's faces, every group added, as a painted page has them.
    struct Painted: Sendable, CustomTestStringConvertible {
        let palette: SkinPalette
        let table: SkinTable

        var testDescription: String { table.id.rawValue }

        func face(_ slot: SkinSlot) throws -> SkinFace {
            try #require(table.faces[slot])
        }
    }

    static let skins = [
        Painted(palette: .parchment, table: SkinTable.parchment.withAllGroups),
        Painted(palette: .starship, table: SkinTable.starship.withAllGroups)
    ]

    @Test("Each painted look has its palette, and Flat none")
    func palettes() {
        #expect(SkinPalette.of(.parchment) == .parchment)
        #expect(SkinPalette.of(.starship) == .starship)
        #expect(SkinPalette.of(.flat) == nil)
        #expect(Skin.flat.palette == nil)
        #expect(Skin(table: .starship, art: .none).palette == .starship)
    }

    @Test("Danger ink reads on a section's face", arguments: skins)
    func dangerReadsOnASection(_ skin: Painted) throws {
        #expect(Contrast.ratio(skin.palette.danger, try skin.face(.section).ground) >= Contrast.readable)
    }

    @Test("A destructive button's ink reads on its plate", arguments: skins)
    func destructiveInkReadsOnItsPlate(_ skin: Painted) {
        #expect(Contrast.ratio(skin.palette.destructiveInk, skin.palette.destructivePlate) >= Contrast.readable)
    }

    @Test("A chip's ink reads on the chosen chip", arguments: skins)
    func chipInkReadsOnTheChosenChip(_ skin: Painted) throws {
        let ink = try skin.face(.chip).ink.primary
        #expect(Contrast.ratio(ink, skin.palette.selectedChip) >= Contrast.readable)
    }

    @Test("Every ink of the page's ground reads on it, for a section's header", arguments: skins)
    func headerReadsOnTheGround(_ skin: Painted) throws {
        let ground = try skin.face(.background)
        #expect(ground.ink.all.allSatisfy { Contrast.ratio($0, ground.ground) >= Contrast.readable })
    }

    /// A value's ink, small print's (`quiet()`) and a label's accent (`paintedLabel()`, `paintedAccent()`) are the
    /// section's own, not the ground's, which is pale on parchment.
    @Test("A row's inks read on its section's face", arguments: skins)
    func rowInksReadOnASection(_ skin: Painted) throws {
        let section = try skin.face(.section)
        #expect(section.ink.all.allSatisfy { Contrast.ratio($0, section.ground) >= Contrast.readable })
    }

    /// A prompt is the well's quiet ink at full strength (`paintedPrompt(on:)`). A well is the same in the device's
    /// light and dark appearance: a face has one ground and one ink, and sets the color scheme its ink needs.
    @Test("A field's inks and its prompt read in its well", arguments: skins)
    func promptReadsInItsWell(_ skin: Painted) throws {
        let well = try skin.face(.field)
        #expect(well.leastContrast() >= Contrast.readable)
        #expect(Contrast.ratio(well.ink.secondary, well.ground) >= Contrast.readable)
    }

    @Test("Only Starship draws a line under its bars")
    func onlyStarshipHasALine() {
        #expect(SkinPalette.parchment.line == nil)
        #expect(SkinPalette.starship.line == 0x28B0D6)
    }
}
