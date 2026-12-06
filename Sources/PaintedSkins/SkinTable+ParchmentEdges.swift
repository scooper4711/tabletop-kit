import ArtPieces
import CoreGraphics

/// Parchment's groups: an app adds the ones it uses (`SkinTable.adding`).
extension SkinTable {
    private static let paper = SkinInk(primary: 0x342010, secondary: 0x4F3820, accent: 0x7A2410)

    private static let brown = SkinInk(primary: 0x2C1C0C, secondary: 0x382210, accent: 0x521205)

    static let parchmentEdges: [SkinSlot: SkinFace] = [
        .subject: torn(SkinFrame(
            edge: .ring(SkinLayer(.piece("parchment-stone"), caps: .all(0.12), tallest: 230)),
            narrowEdge: .ring(SkinLayer(.piece("parchment-stone"), caps: .all(0.12), tallest: 110))).reaching(5)),
        .section: torn(SkinFrame(
            edge: .rails("parchment-rail", isUpright: true, thickness: 9),
            narrowEdge: .rails("parchment-rail", isUpright: true, thickness: 5))
            .with(.studs("parchment-stud"), size: CGSize(width: 17, height: 17)).reaching(3))
    ]

    static let parchmentForms: [SkinSlot: SkinFace] = [
        .groupHeader: SkinFace([SkinLayer(.piece("parchment-row"), caps: .all(0.2), tallest: 60)],
                               ground: 0xB28763, ink: brown),
        .field: SkinFace([SkinLayer(.piece("parchment-number-box"), caps: .all(0.2), tallest: 60)],
                         ground: 0xB7966E, ink: .only(0x2A1A0A)),
        // A band of the book's red, as its chapter tabs are.
        .listHeader: SkinFace([SkinLayer(.color(crimson, opacity: 1))], ground: crimson, ink: .only(gold))
    ]

    static let parchmentLevels: [SkinSlot: SkinFace] = [
        .level: hung([SkinLayer(.piece("parchment-pennant"))], ground: 0xB02823, contentOffset: 6)
    ]

    static let parchmentStandings: [SkinSlot: SkinFace] = [
        .standing: banner("parchment-banner", ground: 0x1F6C79),
        .standingAlternate: banner("parchment-banner-red", ground: 0xAE1435)
    ]

    /// A standing's banner: its words stay on the cloth inside the white border, above where it narrows to its point.
    private static func banner(_ name: String, ground: HexColor) -> SkinFace {
        var face = hung([flag(name)], ground: ground, contentOffset: 0)
        face.wordsArea = CGRect(x: 29, y: 20, width: 60, height: 84)
        return face
    }

    /// Torn parchment inside a frame.
    private static func torn(_ frame: SkinFrame) -> SkinFace {
        var face = SkinFace([SkinLayer(.piece("parchment-torn"), caps: .all(0.14), tallest: 260)],
                            ground: 0xD7B789, ink: paper)
        face.frame = frame
        return face
    }

    /// The picture's own margins fall outside the view.
    private static func flag(_ name: String) -> SkinLayer {
        SkinLayer(.piece(name)).reaching(.init(top: 0.07, bottom: 0.03, sides: 0))
    }

    private static func hung(_ layers: [SkinLayer], ground: HexColor, contentOffset: CGFloat) -> SkinFace {
        var face = SkinFace(layers, ground: ground, ink: .only(0xFFFFFF))
        face.isTextShadowed = true
        face.contentOffset = contentOffset
        return face
    }
}
