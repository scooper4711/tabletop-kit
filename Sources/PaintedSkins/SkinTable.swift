import ArtPieces

/// A skin's faces: which pieces go where. Adding a skin is a table and its pieces.
public struct SkinTable: Sendable, Equatable {
    public let id: SkinID
    public private(set) var faces: [SkinSlot: SkinFace]

    public init(id: SkinID, faces: [SkinSlot: SkinFace]) {
        self.id = id
        self.faces = faces
    }

    /// No faces: every component draws the app's own look.
    public static let flat = SkinTable(id: .flat, faces: [:])

    /// The table with an app's own faces, which win over the shared ones.
    public func adding(_ faces: [SkinSlot: SkinFace]) -> SkinTable {
        SkinTable(id: id, faces: self.faces.merging(faces) { _, added in added })
    }

    /// The names of the pieces its faces draw.
    public var pieces: Set<String> { Set(faces.values.flatMap(\.pieces)) }
}
