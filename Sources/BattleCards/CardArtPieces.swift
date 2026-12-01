import CoreGraphics
import ImageIO
import SwiftUI

/// The UI art battle cards are drawn with: pieces of the Rexard packs the user owns, which each app copies into its
/// own folder at build time (`CardArtImport`), since the art may not be published. A missing piece is drawn as plain
/// color instead.
public struct CardArtPieces: Sendable {
    /// One piece: its name in the folder, where it is among the user's packs, and any retouching it gets.
    public struct Piece: Sendable, Equatable {
        public let name: String
        /// The file's path inside the folder of Rexard packs, as Humble Bundle's downloads unpack.
        public let packPath: String
        /// Parts of the art covered with others as it is copied.
        public var patches: [ArtPatch] = []
    }

    /// Every piece the cards use.
    public static let manifest: [Piece] = [
        // Pathfinder fronts: Fantasy GUI's parchment and frames, Heroic UI's gold, a Shields Badges shield.
        Piece(name: "parchment", packPath: "fantasygui/fantasy_gui_png/bg_01.png"),
        Piece(name: "front-frame", packPath: "fantasygui/fantasy_gui_png/slot_04.png"),
        Piece(name: "back-frame", packPath: "fantasygui/fantasy_gui_png/slot_03.png"),
        Piece(name: "name-ribbon", packPath: "fantasygui/fantasy_gui_png/text_bg_03.png"),
        Piece(name: "gold-rule", packPath: "heroicui/Heroic_UI_png/el_28_01.png"),
        Piece(name: "elite-frame", packPath: "heroicui/Heroic_UI_png/el_29.png"),
        Piece(name: "level-shield", packPath: "shieldsbadges/ShieldsBadges_png/ShieldsBadges_04_a.png",
              patches: shieldWithoutRivets),
        // Pathfinder backs: Legendary Battlegrounds' landscapes.
        Piece(name: "backdrop-lava", packPath: "legendarybattlegrounds/LegendaryBattlegrounds_bg/bg_01.png"),
        Piece(name: "backdrop-ruins", packPath: "legendarybattlegrounds/LegendaryBattlegrounds_bg/bg_02.png"),
        Piece(name: "backdrop-canyon", packPath: "legendarybattlegrounds/LegendaryBattlegrounds_bg/bg_03.png"),
        Piece(name: "backdrop-meadow", packPath: "legendarybattlegrounds/LegendaryBattlegrounds_bg/bg_04.png"),
        Piece(name: "backdrop-snow", packPath: "legendarybattlegrounds/LegendaryBattlegrounds_bg/bg_05.png"),
        // Starfinder: Space Depot UI.
        Piece(name: "panel", packPath: "spacedepotui/SpaceDepotUI_png/bg.png"),
        Piece(name: "space-texture", packPath: "spacedepotui/SpaceDepotUI_png/bg_big.png"),
        Piece(name: "corner-top-left", packPath: "spacedepotui/SpaceDepotUI_png/frame_01_03.png"),
        Piece(name: "corner-top-right", packPath: "spacedepotui/SpaceDepotUI_png/frame_01_04.png"),
        Piece(name: "corner-bottom-left", packPath: "spacedepotui/SpaceDepotUI_png/frame_01_05.png"),
        Piece(name: "corner-bottom-right", packPath: "spacedepotui/SpaceDepotUI_png/frame_01_06.png"),
        Piece(name: "name-bar", packPath: "spacedepotui/SpaceDepotUI_png/button_01_04.png"),
        Piece(name: "level-hexagon", packPath: "spacedepotui/SpaceDepotUI_png/ava_04_04.png")
    ]

    /// The level shield's two rivets would sit behind the level, so the planks beside them cover them: each half
    /// from its own side, then the bottom rivet's shadow from the planks above it.
    static let shieldWithoutRivets = [
        ArtPatch(area: CGRect(x: 0.33, y: 0.1925, width: 0.1575, height: 0.56), offset: CGVector(dx: -0.115, dy: 0)),
        ArtPatch(area: CGRect(x: 0.4725, y: 0.1925, width: 0.145, height: 0.56), offset: CGVector(dx: 0.13, dy: 0)),
        ArtPatch(area: CGRect(x: 0.34, y: 0.71, width: 0.28, height: 0.07), offset: CGVector(dx: 0, dy: -0.165))
    ]

    /// The folder holding the pieces as `<name>.png`; nil when there is none, so every card is drawn plainly.
    public let folder: URL?

    public init(folder: URL?) {
        self.folder = folder
    }

    /// A piece's image; nil when it is missing. A scale above 1 draws it smaller, shrinking a stretched frame's
    /// corners.
    public func image(_ name: String, scale: CGFloat = 1) -> Image? {
        folder.flatMap { Self.cache.image(at: $0.appendingPathComponent(name + ".png")) }
            .map { Image(decorative: $0, scale: scale) }
    }

    /// A card asks for its pieces each time it is drawn, which it is at every step of a drag that resizes it.
    static let cache = CardArtCache()
}

/// The pieces read from their files, emptied when memory runs low. A missing one is looked for again each time.
/// A file rewritten while the app runs keeps its old image.
/// `NSCache` can be used from any thread.
final class CardArtCache: @unchecked Sendable {
    private let images = NSCache<NSURL, CGImage>()

    init() {
        images.totalCostLimit = 64 << 20
    }

    func image(at url: URL) -> CGImage? {
        if let known = images.object(forKey: url as NSURL) { return known }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        images.setObject(image, forKey: url as NSURL, cost: image.bytesPerRow * image.height)
        return image
    }
}

private struct CardArtPiecesKey: EnvironmentKey {
    static let defaultValue = CardArtPieces(folder: nil)
}

extension EnvironmentValues {
    /// The UI art the cards are drawn with.
    public var cardArt: CardArtPieces {
        get { self[CardArtPiecesKey.self] }
        set { self[CardArtPiecesKey.self] = newValue }
    }
}

extension View {
    /// Draws a piece over the view's whole area, stretched, or nothing when it is missing.
    func cardPiece(_ piece: Image?, capInsets: EdgeInsets? = nil) -> some View {
        overlay {
            Group {
                if let piece {
                    if let capInsets {
                        piece.resizable(capInsets: capInsets, resizingMode: .stretch)
                    } else {
                        piece.resizable()
                    }
                }
            }
            // The piece covers the card, so taps go through it to the links and tags underneath.
            .allowsHitTesting(false)
        }
    }
}
