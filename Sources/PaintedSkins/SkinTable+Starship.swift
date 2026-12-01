import ArtPieces

extension SkinTable {
    /// Rexard's Space Depot UI, for Starfinder. Grounds are the pieces' mean colors, measured from the packs.
    public static let starship = SkinTable(id: .starship, faces: surfaces
        .merging(rows) { _, last in last }
        .merging(details) { _, last in last }
        .merging(buttons) { _, last in last }
        .merging(starshipEdges) { _, last in last }
        .merging(starshipForms) { _, last in last }
        .merging(starshipLevels) { _, last in last }
        .merging(starshipStandings) { _, last in last })

    private static let bright = SkinInk(primary: 0xE0EEF4, secondary: 0x8CA4B0, accent: 0x28C0E8)
    private static let dark = SkinInk.only(0x041A24)

    /// Nothing decorates a title here: it takes the bar's ink.
    private static let surfaces: [SkinSlot: SkinFace] = [
        .background: SkinFace([SkinLayer(.piece("starship-background"), middle: .covering),
                               SkinLayer(.color(0x08141E, opacity: 0.47))],
                              ground: 0x12171C, ink: bright),
        .bar: SkinFace([SkinLayer(.color(0x101418, opacity: 1)), SkinLayer(.line(0x28B0D6, thickness: 2))],
                       ground: 0x101418, ink: bright),
        .title: SkinFace([], ground: 0x101418, ink: bright),
        .panel: SkinFace([SkinLayer(.piece("starship-panel"), caps: .all(0.2), tallest: 72, middle: .tiled),
                          SkinLayer(.shaded("starship-panel-edge", 0x5096B0), caps: .all(0.2), tallest: 74)],
                         ground: 0x1F1B16, ink: bright)
    ]

    private static let rows: [SkinSlot: SkinFace] = {
        // Drawn small, so that the plates at its ends leave a row's icon alone.
        let plate = SkinLayer(.piece("starship-row"), caps: .init(horizontal: 0.55, vertical: 0.3), tallest: 26)
        let selected = SkinLayer(.piece("starship-row-selected"), caps: .all(0.28), tallest: 80)
        let acted = SkinInk(primary: 0x96ACB8, secondary: 0x8CA4B0, accent: 0x28C0E8)
        return [
            .row: SkinFace([plate], ground: 0x191817, ink: bright),
            .rowSelected: SkinFace([selected], ground: 0x3C9DAC, ink: dark),
            .rowActed: SkinFace([plate], ground: 0x191817, ink: acted)
        ]
    }()

    private static let details: [SkinSlot: SkinFace] = [
        .numberBox: SkinFace([SkinLayer(.piece("starship-number-box"), caps: .all(0.25))],
                             ground: 0x403524, ink: .only(0xF0E2BE)),
        .portrait: portrait,
        .chip: tinted(SkinLayer(.tinted("starship-chip", standard: 0x2A5664), caps: .all(0.4)), ground: 0x2A5664),
        .gaugeTrack: SkinFace([SkinLayer(.piece("starship-gauge-track"), caps: .all(0.3))],
                              ground: 0x272A28, ink: bright),
        .gaugeFill: gaugeFill(0x3CC86E),
        .gaugeFillAlarming: gaugeFill(0xE6503C)
    ]

    private static let portrait: SkinFace = {
        var face = SkinFace([SkinLayer(.piece("starship-portrait"))], ground: 0x29261F, ink: bright)
        face.front = [SkinLayer(.piece("starship-portrait-frame")).reaching(.all(0.08))]
        face.shape = .hexagon
        return face
    }()

    private static let buttons: [SkinSlot: SkinFace] = [
        .button: tinted(plate(0x586068), ground: 0x586068),
        .buttonPrimary: SkinFace([plate(0x28B0D6)], ground: 0x28B0D6, ink: dark),
        .buttonTinted: tinted(plate(0x586068), ground: 0x586068)
    ]

    private static func plate(_ color: HexColor) -> SkinLayer {
        SkinLayer(.tinted("starship-button", standard: color), caps: .all(0.28), tallest: 80)
    }

    private static func gaugeFill(_ color: HexColor) -> SkinFace {
        SkinFace([SkinLayer(.tinted("starship-gauge-fill", standard: color), caps: .all(0.3))],
                 ground: color, ink: dark)
    }

    private static func tinted(_ layer: SkinLayer, ground: HexColor) -> SkinFace {
        var face = SkinFace([layer], ground: ground, ink: .only(0xFFFFFF))
        face.isTextShadowed = true
        return face
    }
}
