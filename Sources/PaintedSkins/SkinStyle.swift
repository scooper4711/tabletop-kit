/// The user's choice of look, per device. Each app keeps it under its own defaults key, and decides what an unset
/// preference means.
public enum SkinStyle: String, CaseIterable, Identifiable, Sendable {
    case painted
    case flat

    public var id: Self { self }

    /// What a menu or a setting calls it. The setting itself is called "Style".
    public var title: String {
        switch self {
        case .painted: return "Painted"
        case .flat: return "Flat"
        }
    }
}

/// The game a screen shows, which picks the painted skin.
public enum SkinGame: CaseIterable, Sendable {
    case pathfinder
    case starfinder

    var skin: SkinID {
        switch self {
        case .pathfinder: return .parchment
        case .starfinder: return .starship
        }
    }
}

/// A look the components can wear.
public enum SkinID: String, CaseIterable, Sendable {
    /// The app's own look, without art.
    case flat
    /// Rexard's Fantasy GUI, for Pathfinder.
    case parchment
    /// Rexard's Space Depot UI, for Starfinder.
    case starship

    /// The skin a request gets: flat when asked for or when the art isn't complete, else the game's.
    public static func resolve(_ request: SkinRequest) -> SkinID {
        guard request.style == .painted, request.completeSkins.contains(request.game.skin) else { return .flat }
        return request.game.skin
    }
}

/// What decides a skin.
public struct SkinRequest: Sendable {
    public var style: SkinStyle
    public var game: SkinGame
    /// The painted skins whose art is all there.
    public var completeSkins: Set<SkinID>

    public init(style: SkinStyle, game: SkinGame, completeSkins: Set<SkinID>) {
        self.style = style
        self.game = game
        self.completeSkins = completeSkins
    }
}
