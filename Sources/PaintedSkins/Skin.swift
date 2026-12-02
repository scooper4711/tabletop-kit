import ArtPieces
import SwiftUI

/// A resolved skin: its table, and the art to draw it with.
public struct Skin: Sendable {
    public let table: SkinTable
    public let art: SkinArt

    public init(table: SkinTable, art: SkinArt) {
        self.table = table
        self.art = art
    }

    /// The app's own look.
    public static let flat = Skin(table: .flat, art: .none)

    public var id: SkinID { table.id }

    /// A slot's face; nil when the skin leaves the slot to the app's own drawing.
    public func face(_ slot: SkinSlot) -> SkinFace? {
        table.faces[slot]
    }
}

extension Skin: Equatable {
    public static func == (first: Skin, second: Skin) -> Bool {
        first.art === second.art && first.table == second.table
    }
}

private struct SkinKey: EnvironmentKey {
    static let defaultValue = Skin.flat
}

extension EnvironmentValues {
    /// The skin the components wear. Flat unless something sets it, for the whole app or for any part of it.
    public var skin: Skin {
        get { self[SkinKey.self] }
        set { self[SkinKey.self] = newValue }
    }
}

extension HexColor {
    /// The color, opaque, in sRGB.
    public var color: Color {
        Color(.sRGB, red: components[0], green: components[1], blue: components[2])
    }
}
