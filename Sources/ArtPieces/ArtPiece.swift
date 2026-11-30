import Foundation

/// One piece of the Rexard packs the user owns: its name in an app's folder, where it is among the packs, and what
/// is done to it as it is copied.
public struct ArtPiece: Sendable, Equatable {
    /// How a piece is kept.
    public enum Finish: String, Sendable, Codable {
        /// As the pack has it.
        case painted
        /// Its shading alone, in grays, so an app can draw it in any color (`ArtShading`).
        case shading
    }

    /// The largest long side of a piece that names none.
    public static let standardLargestSide = 1600

    public let name: String
    /// The file's path inside the folder of Rexard packs, as Humble Bundle's downloads unpack.
    public let packPath: String
    public var finish: Finish
    /// A piece larger than this on its long side is scaled down.
    public var largestSide: Int
    /// Parts of the art covered with others as it is copied.
    public var patches: [ArtPatch]

    public init(name: String, packPath: String, finish: Finish = .painted,
                largestSide: Int = standardLargestSide, patches: [ArtPatch] = []) {
        self.name = name
        self.packPath = packPath
        self.finish = finish
        self.largestSide = largestSide
        self.patches = patches
    }
}

/// The form of an app's list of extra pieces: a JSON array of objects with a `name` and a `packPath`, and where they
/// differ from the standard, a `finish` and a `largestSide`. Patches can't be written in it.
extension ArtPiece: Decodable {
    private enum CodingKeys: String, CodingKey {
        case name, packPath, finish, largestSide
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(name: try values.decode(String.self, forKey: .name),
                  packPath: try values.decode(String.self, forKey: .packPath),
                  finish: try values.decodeIfPresent(Finish.self, forKey: .finish) ?? .painted,
                  largestSide: try values.decodeIfPresent(Int.self, forKey: .largestSide) ?? Self.standardLargestSide)
    }

    /// The pieces a JSON file lists.
    public static func list(at url: URL) throws -> [ArtPiece] {
        try JSONDecoder().decode([ArtPiece].self, from: Data(contentsOf: url))
    }
}
