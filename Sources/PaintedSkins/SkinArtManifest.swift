import ArtPieces

/// The pieces the apps share. An app's own are in a list of its own (`ArtPiece.list(at:)`).
///
/// The list only grows: an app may be on an older kit than its `Artwork` submodule, or the other way around, so a
/// piece leaves only once every app has moved past it. Each pack path is written out whole, in one literal:
/// toolkit-artwork's `sync.py` reads them from this file.
public enum SkinArtManifest {
    public static let pieces: [ArtPiece] = parchment + starship

    /// Pieces no face of this kit draws, kept in the shared artwork for the apps on older kits that still do. Nothing
    /// imports them; each goes once every app requires a kit after the one that stopped drawing it.
    static let retired: [ArtPiece] = [
        // The list header's, until kit 1.31.0 (#153).
        ArtPiece(name: "parchment-list-header", packPath: "fantasygui/fantasy_gui_png/text_bg_04.png")
    ]

    /// The shared pieces, those of the groups the app uses, and its extra ones, whose names have to be new.
    public static func pieces(groups: Set<SkinGroup> = [], adding extras: [ArtPiece]) throws -> [ArtPiece] {
        let all = pieces + SkinGroup.allCases.filter(groups.contains).flatMap(\.pieces) + extras
        let repeated = Dictionary(grouping: all, by: \.name).filter { $0.value.count > 1 }.keys.sorted()
        guard repeated.isEmpty else { throw SkinArtError.repeatedNames(repeated) }
        return all
    }

    /// Fantasy GUI. The longest sides are three times the size a piece is drawn at, or its own size.
    private static let parchment: [ArtPiece] = [
        ArtPiece(name: "parchment-background", packPath: "fantasygui/fantasy_gui_png/bg.png"),
        ArtPiece(name: "parchment-bar", packPath: "fantasygui/fantasy_gui_png/text_bg_02.png", finish: .shading),
        ArtPiece(name: "parchment-ribbon", packPath: "fantasygui/fantasy_gui_png/text_bg_03.png"),
        ArtPiece(name: "parchment-panel", packPath: "fantasygui/fantasy_gui_png/bg_02.png"),
        ArtPiece(name: "parchment-row", packPath: "fantasygui/fantasy_gui_png/text_bg_02.png"),
        ArtPiece(name: "parchment-row-stone", packPath: "blackcrusaderui/BlackCrusaderUI_png/BlackCrusaderUI_el_08.png",
                 finish: .shading),
        ArtPiece(name: "parchment-row-banner", packPath: "fantasygui/fantasy_gui_png/text_bg_03.png", finish: .shading),
        ArtPiece(name: "parchment-frame", packPath: "fantasygui/fantasy_gui_png/button_03_frame.png",
                 finish: .shading),
        ArtPiece(name: "parchment-number-box", packPath: "fantasygui/fantasy_gui_png/button_04_bg.png"),
        ArtPiece(name: "parchment-portrait", packPath: "fantasygui/fantasy_gui_png/frame_02_01.png"),
        ArtPiece(name: "parchment-portrait-frame", packPath: "fantasygui/fantasy_gui_png/frame_02_02.png"),
        ArtPiece(name: "parchment-chip", packPath: "fantasygui/fantasy_gui_png/button_08.png", finish: .shading,
                 largestSide: 420),
        ArtPiece(name: "parchment-gauge-track", packPath: "fantasygui/fantasy_gui_png/scale_01_07.png"),
        ArtPiece(name: "parchment-gauge-fill", packPath: "fantasygui/fantasy_gui_png/scale_02_06.png"),
        ArtPiece(name: "parchment-gauge-alarm", packPath: "fantasygui/fantasy_gui_png/scale_03_05.png"),
        ArtPiece(name: "parchment-gauge-edge", packPath: "fantasygui/fantasy_gui_png/scale_02_04.png"),
        ArtPiece(name: "parchment-button", packPath: "fantasygui/fantasy_gui_png/button_01.png", finish: .shading)
    ]

    /// Space Depot UI.
    private static let starship: [ArtPiece] = [
        ArtPiece(name: "starship-background", packPath: "spacedepotui/SpaceDepotUI_png/bg_big.png"),
        ArtPiece(name: "starship-panel", packPath: "spacedepotui/SpaceDepotUI_png/el_08_01.png"),
        ArtPiece(name: "starship-panel-edge", packPath: "spacedepotui/SpaceDepotUI_png/el_08_02.png",
                 finish: .shading),
        ArtPiece(name: "starship-row", packPath: "spacedepotui/SpaceDepotUI_png/button_01_01.png"),
        ArtPiece(name: "starship-row-selected", packPath: "spacedepotui/SpaceDepotUI_png/button_01_04.png"),
        ArtPiece(name: "starship-number-box", packPath: "spacedepotui/SpaceDepotUI_png/el_05_01.png"),
        ArtPiece(name: "starship-portrait", packPath: "spacedepotui/SpaceDepotUI_png/ava_04_03.png"),
        ArtPiece(name: "starship-portrait-frame", packPath: "spacedepotui/SpaceDepotUI_png/ava_04_01.png"),
        ArtPiece(name: "starship-chip", packPath: "spacedepotui/SpaceDepotUI_png/el_08_03.png", finish: .shading),
        ArtPiece(name: "starship-gauge-track", packPath: "spacedepotui/SpaceDepotUI_png/hp_01.png"),
        ArtPiece(name: "starship-gauge-fill", packPath: "spacedepotui/SpaceDepotUI_png/hp_02.png", finish: .shading),
        ArtPiece(name: "starship-button", packPath: "spacedepotui/SpaceDepotUI_png/button_01_04.png",
                 finish: .shading)
    ]
}

/// What can be wrong with an app's extra pieces.
public enum SkinArtError: Error, Equatable {
    /// Two pieces would be copied to the same file.
    case repeatedNames([String])
}
