import ArtPieces

/// An app's skins: the shared tables with its own faces added, and the extra pieces it needs. Whether a skin's art is
/// complete is decided here, so one app's missing piece can't turn another app flat.
public struct SkinCatalog: Sendable {
    private let tables: [SkinID: SkinTable]
    private let extraPieces: Set<String>

    /// - Parameters:
    ///   - tables: The painted skins' tables.
    ///   - extraPieces: The names of pieces the app draws outside its tables, such as icons.
    public init(tables: [SkinTable] = [.parchment, .starship], extraPieces: Set<String> = []) {
        self.tables = Dictionary(tables.map { ($0.id, $0) }) { _, last in last }
        self.extraPieces = extraPieces
    }

    /// Whether every piece a skin needs is there. A skin is whole or it isn't used.
    @MainActor
    public func hasArt(for id: SkinID, in art: SkinArt) -> Bool {
        tables[id] != nil && id != .flat && missingPieces(for: id, in: art).isEmpty
    }

    /// The pieces a skin lacks, by name: why an app is Flat when Painted is chosen. Only pieces the app's own tables
    /// and extras ask for count.
    @MainActor
    public func missingPieces(for id: SkinID, in art: SkinArt) -> [String] {
        guard let table = tables[id], id != .flat else { return [] }
        return table.pieces.union(extraPieces).filter { !art.hasPiece($0) }.sorted()
    }

    /// The painted skins that can be used. Without any, an app offers no choice of style.
    @MainActor
    public func completeSkins(in art: SkinArt) -> Set<SkinID> {
        Set(SkinID.allCases.filter { hasArt(for: $0, in: art) })
    }

    /// The skin for a style and a game, flat when its art isn't complete.
    @MainActor
    public func skin(_ style: SkinStyle, for game: SkinGame, art: SkinArt) -> Skin {
        let request = SkinRequest(style: style, game: game, completeSkins: completeSkins(in: art))
        guard let table = tables[SkinID.resolve(request)] else { return .flat }
        return Skin(table: table, art: art)
    }
}
