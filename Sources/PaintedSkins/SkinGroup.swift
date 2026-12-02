/// Faces an app opts into, with their pieces. An app that doesn't use a group needs none of its art.
public enum SkinGroup: String, CaseIterable, Sendable {
    /// `SkinEdge.subject` and `.section`.
    case edges
    /// Group headers, list headers and text fields.
    case forms
    /// `SkinLevel`.
    case levels
    /// `SkinStanding`.
    case standings

    func faces(of skin: SkinID) -> [SkinSlot: SkinFace] {
        switch (self, skin) {
        case (_, .flat): return [:]
        case (.edges, .parchment): return SkinTable.parchmentEdges
        case (.edges, .starship): return SkinTable.starshipEdges
        case (.forms, .parchment): return SkinTable.parchmentForms
        case (.forms, .starship): return SkinTable.starshipForms
        case (.levels, .parchment): return SkinTable.parchmentLevels
        case (.levels, .starship): return SkinTable.starshipLevels
        case (.standings, .parchment): return SkinTable.parchmentStandings
        case (.standings, .starship): return SkinTable.starshipStandings
        }
    }
}

extension SkinTable {
    /// The table with a group's faces: `SkinTable.parchment.adding(.edges)`. An app adds its own faces after them.
    public func adding(_ group: SkinGroup) -> SkinTable {
        adding(group.faces(of: id))
    }
}
