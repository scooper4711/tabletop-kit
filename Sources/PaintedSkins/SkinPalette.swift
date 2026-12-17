import ArtPieces

/// The colors a painted page adds to a skin's faces (tabletop-kit#202): the ink and plates its faces don't have, for
/// destructive controls, a chosen chip and the line under a bar. Each is ink that reads at 4.5 to 1 on the face it
/// lies on, or a ground under a face's own ink; the tests check them against the faces.
public struct SkinPalette: Sendable, Equatable {
    /// A destructive control straight on a section's face: a remove button, a borderless Delete.
    public let danger: HexColor
    /// A destructive button's plate, a shade darker than a plain button's, so that its red ink reads on it.
    public let destructivePlate: HexColor
    /// The ink on a destructive button's plate.
    public let destructiveInk: HexColor
    /// The chosen chip of a choice, under a chip's white ink.
    public let selectedChip: HexColor
    /// The line under a bar and under a section's header; nil where the skin draws none.
    public let line: HexColor?

    /// Parchment's, for Pathfinder: oxblood, a shade darker where it is ink.
    public static let parchment = SkinPalette(danger: 0x8F1A0B, destructivePlate: 0x6A5C4A,
                                              destructiveInk: 0xFFD9CF, selectedChip: 0x922B13, line: nil)

    /// Starship's, for Starfinder, on dark glass, with the cyan line of its bars.
    public static let starship = SkinPalette(danger: 0xFF7A66, destructivePlate: 0x454C53,
                                             destructiveInk: 0xFFB3A6, selectedChip: 0x10708F, line: 0x28B0D6)

    /// A look's palette; nil in Flat, where the system draws these with its own colors, which change with the light
    /// and dark appearance as no fixed color can.
    public static func of(_ id: SkinID) -> SkinPalette? {
        switch id {
        case .parchment: parchment
        case .starship: starship
        case .flat: nil
        }
    }
}

extension Skin {
    /// The colors its painted pages add to its faces; nil in Flat. Disfavored, so that an app's own `palette` on
    /// `Skin` (Turnkeeper's, until it adopts this one) is the one its code calls.
    @_disfavoredOverload
    public var palette: SkinPalette? { SkinPalette.of(id) }
}
