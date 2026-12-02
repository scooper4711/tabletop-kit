import ArtPieces

extension SkinTable {
    /// Rexard's Space Depot UI, for Starfinder. Grounds are the pieces' mean colors, measured from the packs.
    public static let starship = SkinTable(id: .starship, faces: surfaces
        .merging(rows) { _, last in last }
        .merging(details) { _, last in last }
        .merging(buttons) { _, last in last })

    private static let bright = SkinInk(primary: 0xE0EEF4, secondary: 0x8CA4B0, accent: 0x28C0E8)
    private static let dark = SkinInk.only(0x041A24)

    /// Nothing decorates a title here: it takes the bar's ink.
    private static let surfaces: [SkinSlot: SkinFace] = [
        .background: SkinFace([SkinLayer(.piece("starship-background"), middle: .covering),
                               SkinLayer(.color(0x08141E, opacity: 0.47))],
                              ground: 0x12171C, ink: bright),
        .bar: bar,
        .title: SkinFace([], ground: 0x101418, ink: bright),
        .popover: SkinFace([SkinLayer(.piece("starship-panel"), caps: .all(0.2), tallest: 72, middle: .tiled)
                                .reaching(.all(0.3))], ground: 0x1F1B16, ink: bright),
        .panel: SkinFace([SkinLayer(.piece("starship-panel"), caps: .all(0.2), tallest: 72, middle: .tiled),
                          SkinLayer(.shaded("starship-panel-edge", 0x5096B0), caps: .all(0.2), tallest: 74)],
                         ground: 0x1F1B16, ink: bright)
    ]

    private static let bar: SkinFace = {
        var face = SkinFace([SkinLayer(.color(0x101418, opacity: 1)), SkinLayer(.line(0x28B0D6, thickness: 2))],
                            ground: 0x101418, ink: bright)
        face.runsUnderSafeArea = true
        return face
    }()

    private static let rows: [SkinSlot: SkinFace] = {
        let waiting = hexagon(.tinted("starship-button", standard: 0x10384A), edge: 0x2EA8CC)
        let acted = hexagon(.tinted("starship-button", standard: 0x2C424E), edge: 0x3E5560, shade: 0.55)
        let selected = SkinFace([plate(.piece("starship-row-selected")),
                                 SkinLayer(.outline(0x9CF0FF, thickness: 2.5)).cut(to: .plate)],
                                ground: 0x3C9DAC, ink: dark)
        var row = SkinFace(waiting, ground: 0x10384A, ink: .init(primary: 0xE0EEF4, secondary: 0xB4C8D2,
                                                                accent: 0x5AD0F0))
        var rowActed = SkinFace(acted, ground: 0x18242B, ink: .init(primary: 0x96ACB8, secondary: 0x8CA4B0,
                                                                   accent: 0x28C0E8))
        row.otherInks = [dark] + SkinInk.plain
        rowActed.otherInks = [bright, dark] + SkinInk.plain
        return [.row: row, .rowSelected: selected, .rowActed: rowActed,
                .bannerRow: row, .bannerRowSelected: selected, .bannerRowActed: rowActed]
    }()

    private static func hexagon(_ paint: SkinLayer.Paint, edge: HexColor, shade: Double = 1) -> [SkinLayer] {
        [plate(paint).shaded(by: shade), SkinLayer(.outline(edge, thickness: 2.5)).cut(to: .plate)]
    }

    /// A rounded piece cut to a hexagon. It reaches out so that only its middle shows, without its own rim.
    private static func plate(_ paint: SkinLayer.Paint) -> SkinLayer {
        SkinLayer(paint, caps: .all(0.28), tallest: 80).reaching(.all(0.2)).cut(to: .plate)
    }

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
