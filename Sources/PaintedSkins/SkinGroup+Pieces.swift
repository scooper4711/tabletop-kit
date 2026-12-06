import ArtPieces

/// The groups' pieces. The rules of `SkinArtManifest` hold here too: the lists only grow, and each pack path is written
/// out whole for toolkit-artwork's `sync.py`.
extension SkinGroup {
    /// The pieces the group's faces draw besides the shared ones.
    public var pieces: [ArtPiece] {
        switch self {
        case .edges: return Self.edgesPieces
        case .forms: return Self.formsPieces
        case .levels: return Self.levelsPieces
        case .standings: return Self.standingsPieces
        }
    }

    private static let edgesPieces: [ArtPiece] = [
        ArtPiece(name: "parchment-torn", packPath: "fantasygui/fantasy_gui_png/bg_01.png"),
        ArtPiece(name: "parchment-stone", packPath: "fantasygui/fantasy_gui_png/slot_04.png"),
        ArtPiece(name: "parchment-rail", packPath: "fantasygui/fantasy_gui_png/frame_01_05.png"),
        ArtPiece(name: "parchment-stud", packPath: "fantasygui/fantasy_gui_png/frame_01_01.png"),
        ArtPiece(name: "starship-bracket-top-left", packPath: "spacedepotui/SpaceDepotUI_png/frame_01_03.png"),
        ArtPiece(name: "starship-bracket-top-right", packPath: "spacedepotui/SpaceDepotUI_png/frame_01_04.png"),
        ArtPiece(name: "starship-bracket-bottom-left", packPath: "spacedepotui/SpaceDepotUI_png/frame_01_05.png"),
        ArtPiece(name: "starship-bracket-bottom-right", packPath: "spacedepotui/SpaceDepotUI_png/frame_01_06.png"),
        ArtPiece(name: "starship-rail", packPath: "spacedepotui/SpaceDepotUI_png/frame_br_01.png"),
        ArtPiece(name: "starship-rail-corner", packPath: "spacedepotui/SpaceDepotUI_png/frame_br_02.png")
    ]

    private static let formsPieces: [ArtPiece] = [
        // No face names it since the list header became a band of red (#153). It stays for the apps on kit 1.31.0
        // and earlier, whose list header paints it, and can go once every app requires a later kit (SkinArtManifest).
        ArtPiece(name: "parchment-list-header", packPath: "fantasygui/fantasy_gui_png/text_bg_04.png")
    ]

    private static let levelsPieces: [ArtPiece] = [
        ArtPiece(name: "parchment-pennant", packPath: "fantasygui/fantasy_gui_png/banner_01_01.png"),
        ArtPiece(name: "starship-level", packPath: "spacedepotui/SpaceDepotUI_png/ava_04_03.png"),
        ArtPiece(name: "starship-level-frame", packPath: "spacedepotui/SpaceDepotUI_png/ava_04_04.png")
    ]

    private static let standingsPieces: [ArtPiece] = [
        ArtPiece(name: "parchment-banner", packPath: "fantasybanners/Flags/flag_02_blue01.png", largestSide: 560),
        ArtPiece(name: "parchment-banner-red", packPath: "fantasybanners/Flags/flag_02_red.png", largestSide: 560),
        ArtPiece(name: "starship-plate", packPath: "spacedepotui/SpaceDepotUI_png/el_12_01.png"),
        ArtPiece(name: "starship-plate-frame", packPath: "spacedepotui/SpaceDepotUI_png/el_12_03.png",
                 finish: .shading)
    ]
}
