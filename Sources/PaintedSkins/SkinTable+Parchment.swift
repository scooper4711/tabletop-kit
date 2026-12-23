import ArtPieces

extension SkinTable {
    /// Rexard's Fantasy GUI, for Pathfinder. Grounds are the pieces' mean colors, measured from the packs.
    public static let parchment = SkinTable(id: .parchment, faces: surfaces
        .merging(rows) { _, last in last }
        .merging(banners) { _, last in last }
        .merging(details) { _, last in last }
        .merging(buttons) { _, last in last })

    private static let bright = SkinInk(primary: 0xFFF4DC, secondary: 0xDCC8AA, accent: gold)
    /// The Player Core's deep red and its gold, sampled from its chapter tabs (Stephen, 2026-12-07).
    public static let crimson: HexColor = 0x5A1312
    public static let gold: HexColor = 0xDDBC75
    private static let cream: HexColor = 0xDDBD8C
    private static let darkBrown = SkinInk(primary: 0x1C1006, secondary: 0x22150A, accent: 0x3C0A02)

    private static let surfaces: [SkinSlot: SkinFace] = [
        .background: SkinFace([SkinLayer(.piece("parchment-background"), middle: .covering)],
                              ground: 0x21232F, ink: bright),
        .bar: bar,
        // The name sits on the ribbon's banner, its upper half, so its tails hang below.
        .title: SkinFace([SkinLayer(.piece("parchment-ribbon"), caps: .init(horizontal: 0.62, vertical: 0))
            .reaching(.init(top: 0.2, bottom: 1.2, sides: 1.3))],
                         ground: 0xDABA8D, ink: .init(primary: 0x342010, secondary: 0x4A3018, accent: 0x7A2410)),
        .popover: SkinFace([SkinLayer(.piece("parchment-panel"), middle: .covering).reaching(.all(0.2))],
                           ground: 0xD3B486, ink: .init(primary: 0x342010, secondary: 0x4F3820, accent: 0x7A2410)),
        .panel: SkinFace([SkinLayer(.piece("parchment-panel"), caps: .all(0.22), tallest: 174)],
                         ground: 0xD3B486, ink: .init(primary: 0x342010, secondary: 0x4F3820, accent: 0x7A2410))
    ]

    private static let bar: SkinFace = {
        var face = SkinFace([SkinLayer(.shaded("parchment-bar", 0x4A3A2E),
                                        caps: .all(0.1), tallest: 80)],
                            ground: 0x4A3A2E, ink: bright)
        face.runsUnderSafeArea = true
        return face
    }()

    private static let rows: [SkinSlot: SkinFace] = {
        let stone = SkinLayer(.tinted("parchment-row-stone", standard: crimson), caps: .all(0.3), tallest: 80)
        let frame = SkinLayer(.shaded("parchment-frame", gold), caps: .all(0.3), tallest: 80)
        return [
            .row: stoneRow([stone], shade: 1, ink: bright),
            .rowSelected: stoneRow([stone, frame], shade: 1.5, ink: .init(primary: 0xFFFFFF, secondary: 0xFFF4DC,
                                                                        accent: gold)),
            .rowActed: stoneRow([stone], shade: 0.5, ink: .init(primary: 0xC0B0A0, secondary: 0xB9AD9B,
                                                                accent: 0xD2B070))
        ]
    }()

    /// A row's stone, in any color: the ink is light, or dark on a color that is.
    private static func stoneRow(_ layers: [SkinLayer], shade: Double, ink: SkinInk) -> SkinFace {
        var face = SkinFace(layers.prefix(1).map { $0.shaded(by: shade) } + layers.dropFirst(),
                            ground: crimson.scaled(by: shade), ink: ink)
        face.otherInks = [bright, darkBrown] + SkinInk.plain
        return face
    }

    /// The ribbon's banner. It is the upper 122 of the piece's 225 rows; the rest and the tails are cut off.
    private static let banners: [SkinSlot: SkinFace] = {
        let paper = SkinLayer(.tinted("parchment-row-banner", standard: cream),
                              caps: .init(horizontal: 0.62, vertical: 0))
            .reaching(.init(top: 0, bottom: 0.84, sides: 0.98)).cut(to: .banner)
        // Gold shows against the page and red against the paper; neither shows against both. The gold is drawn over the
        // red's outer half (Stephen, tabletop-kit#210). Together 6 points: a Mac's list rows are as low as 37.
        let edges = [SkinLayer(.outline(crimson, thickness: 6)), SkinLayer(.outline(gold, thickness: 3))]
            .map { $0.cut(to: .banner) }
        return [
            .bannerRow: bannerRow([paper], shade: 1),
            .bannerRowSelected: bannerRow([paper] + edges, shade: 1.06),
            .bannerRowActed: bannerRow([paper], shade: 0.72)
        ]
    }()

    private static func bannerRow(_ layers: [SkinLayer], shade: Double) -> SkinFace {
        var face = SkinFace(layers.prefix(1).map { $0.shaded(by: shade) } + layers.dropFirst(),
                            ground: cream.scaled(by: shade), ink: darkBrown)
        face.otherInks = [bright] + SkinInk.plain
        return face
    }

    private static let details: [SkinSlot: SkinFace] = [
        .numberBox: SkinFace([SkinLayer(.piece("parchment-number-box"), caps: .all(0.2))],
                             ground: 0xB7966E, ink: .only(0x2A1A0A)),
        .portrait: portrait,
        .chip: chip,
        .gaugeTrack: SkinFace([SkinLayer(.piece("parchment-gauge-track"), caps: .all(0.3))],
                              ground: 0x453428, ink: bright),
        .gaugeFill: SkinFace([SkinLayer(.piece("parchment-gauge-fill"), caps: .all(0.3))],
                             ground: 0x648C19, ink: .only(0x101800)),
        .gaugeFillAlarming: SkinFace([SkinLayer(.piece("parchment-gauge-alarm"), caps: .all(0.3))],
                                     ground: 0xAB2F0B, ink: .only(0xFFFFFF)),
        .gaugeEdge: SkinFace([SkinLayer(.piece("parchment-gauge-edge"), caps: .all(0.3))],
                             ground: 0x453428, ink: bright)
    ]

    private static let portrait: SkinFace = {
        var face = SkinFace([SkinLayer(.piece("parchment-portrait"))], ground: 0x50453B, ink: bright)
        face.front = [SkinLayer(.piece("parchment-portrait-frame")).reaching(.all(0.08))]
        face.shape = .circle
        return face
    }()

    private static let chip: SkinFace = {
        let layer = SkinLayer(.tinted("parchment-chip", standard: 0x6A4A32), caps: .all(0.45))
        return tinted(layer, ground: 0x6A4A32)
    }()

    private static let buttons: [SkinSlot: SkinFace] = [
        .button: plate(0x786854),
        .buttonPrimary: plate(0x1F76A0),
        .buttonTinted: plate(0x786854)
    ]

    private static func plate(_ color: HexColor) -> SkinFace {
        tinted(SkinLayer(.tinted("parchment-button", standard: color), caps: .all(0.3), tallest: 80), ground: color)
    }

    private static func tinted(_ layer: SkinLayer, ground: HexColor) -> SkinFace {
        var face = SkinFace([layer], ground: ground, ink: .only(0xFFFFFF))
        face.isTextShadowed = true
        return face
    }
}
