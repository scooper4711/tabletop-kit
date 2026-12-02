import ArtPieces
import CoreGraphics

/// Starship's groups: an app adds the ones it uses (`SkinTable.adding`).
extension SkinTable {
    static let starshipEdges: [SkinSlot: SkinFace] = [
        .subject: metal(
            [ground, SkinLayer(.shaded("starship-panel-edge", 0x5096B0), caps: .all(0.2), tallest: 74)],
            frame: SkinFrame(edge: .none, narrowEdge: .outline(0x8FA3AE, thickness: 3))
                .with(.each(["starship-bracket-top-left", "starship-bracket-top-right",
                             "starship-bracket-bottom-left", "starship-bracket-bottom-right"]),
                      size: CGSize(width: 34, height: 39)).reaching(5)),
        .section: metal([ground], frame: SkinFrame(
            edge: .rails("starship-rail", isUpright: false, thickness: 4),
            narrowEdge: .rails("starship-rail", isUpright: false, thickness: 3))
            .with(.mirrored("starship-rail-corner"), size: CGSize(width: 64, height: 64)).reaching(2))
    ]

    static let starshipForms: [SkinSlot: SkinFace] = [
        .groupHeader: header,
        .field: SkinFace([SkinLayer(.piece("starship-number-box"), caps: .all(0.25), tallest: 60)],
                         ground: 0x403524, ink: .only(0xF0E2BE)),
        .listHeader: SkinFace([SkinLayer(.color(0x061622, opacity: 1)), SkinLayer(.line(0x28B0D6, thickness: 2))],
                              ground: 0x061622, ink: .only(0x28C0E8))
    ]

    static let starshipLevels: [SkinSlot: SkinFace] = [
        .level: SkinFace([SkinLayer(.piece("starship-level")), SkinLayer(.piece("starship-level-frame"))],
                         ground: 0x29261E, ink: starshipInk)
    ]

    static let starshipStandings: [SkinSlot: SkinFace] = [.standing: plate, .standingAlternate: plate]

    private static let starshipInk = SkinInk(primary: 0xE0EEF4, secondary: 0x96AEBA, accent: 0x28C0E8)
    private static let ground = SkinLayer(.piece("starship-panel"), caps: .all(0.2), tallest: 72, middle: .tiled)

    private static let plate = SkinFace(
        [SkinLayer(.piece("starship-plate")).reaching(.all(-0.06)),
         SkinLayer(.shaded("starship-plate-frame", 0x607884))],
        ground: 0x252320, ink: starshipInk)

    private static let header: SkinFace = {
        var face = SkinFace([SkinLayer(.shaded("starship-button", 0x245462), caps: .all(0.28), tallest: 60)],
                            ground: 0x245462, ink: .only(0xFFFFFF))
        face.isTextShadowed = true
        return face
    }()

    private static func metal(_ layers: [SkinLayer], frame: SkinFrame) -> SkinFace {
        var face = SkinFace(layers, ground: 0x1F1B16, ink: starshipInk)
        face.frame = frame
        return face
    }
}
