import ArtPieces
import CoreGraphics
import Foundation

/// The painted skins as data, for a platform that can't read the Swift tables (R5a.25). The format is specified in
/// `docs/specs/tabletop-kit/skin-data-format.md`.
public enum SkinData {
    /// Raised when a reader of the old format would draw something wrong with the new file, not for additions alone.
    public static let format = 1
}

/// Why skin data can't be read.
public enum SkinDataError: Error, Equatable {
    /// A format this kit doesn't know.
    case unsupportedFormat(Int)
    /// A `kind` of a paint, an edge or corners that this kit doesn't know.
    case unknownKind(String, of: String)
    /// A skin other than a painted one.
    case unknownSkin(String)
    case invalidColor(String)
    /// Something the format doesn't have, or not as the format writes it, at this path.
    case unexpectedContent(at: String)
}

extension SkinCatalog {
    /// The catalog in the format other platforms read: every face the app draws, its own included.
    public func encodedData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(SkinCatalogFile(catalog: self))
    }

    /// A catalog read from the format, refusing anything the format doesn't have.
    public init(data: Data) throws {
        let given = try JSONSerialization.jsonObject(with: data)
        let format = (given as? [String: Any])?["format"] as? Int
        guard format == SkinData.format else { throw SkinDataError.unsupportedFormat(format ?? 0) }
        let file = try JSONDecoder().decode(SkinCatalogFile.self, from: data)
        self = file.catalog
        // Whatever the decoder skipped is missing when the catalog is written again.
        let written = try JSONSerialization.jsonObject(with: encodedData())
        if let path = SkinDataPaths.firstDifference(given, written) {
            throw SkinDataError.unexpectedContent(at: path)
        }
    }
}

/// The file's top level.
struct SkinCatalogFile: Codable {
    let catalog: SkinCatalog

    private enum CodingKeys: String, CodingKey {
        case extraPieces, extraPiecesBySkin, format, skins
    }

    private struct Table: Codable {
        let faces: [String: SkinFace]
    }

    init(catalog: SkinCatalog) {
        self.catalog = catalog
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(SkinData.format, forKey: .format)
        let skins = catalog.tables.filter { $0.key != .flat }.map { id, table in
            (id.rawValue, Table(faces: Dictionary(uniqueKeysWithValues: table.faces.map {
                ($0.key.rawValue, $0.value)
            })))
        }
        try container.encode(Dictionary(uniqueKeysWithValues: skins), forKey: .skins)
        try container.encode(catalog.extraPieces.sorted(), forKey: .extraPieces)
        let bySkin = catalog.extraPiecesBySkin.map { ($0.key.rawValue, $0.value.sorted()) }
        try container.encode(Dictionary(uniqueKeysWithValues: bySkin), forKey: .extraPiecesBySkin)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let skins = try container.decode([String: Table].self, forKey: .skins)
        let tables = try skins.map { name, table in
            SkinTable(id: try Self.paintedSkin(name), faces: Dictionary(uniqueKeysWithValues: table.faces.map {
                (SkinSlot(rawValue: $0.key), $0.value)
            }))
        }
        let bySkin = try container.decode([String: [String]].self, forKey: .extraPiecesBySkin)
        catalog = SkinCatalog(tables: tables.sorted { $0.id.rawValue < $1.id.rawValue },
                              extraPieces: Set(try container.decode([String].self, forKey: .extraPieces)),
                              extraPiecesBySkin: Dictionary(uniqueKeysWithValues: try bySkin.map {
                                  (try Self.paintedSkin($0.key), Set($0.value))
                              }))
    }

    private static func paintedSkin(_ name: String) throws -> SkinID {
        guard let id = SkinID(rawValue: name), id != .flat else { throw SkinDataError.unknownSkin(name) }
        return id
    }
}

/// Where two decoded JSON documents first differ.
enum SkinDataPaths {
    static func firstDifference(_ given: Any, _ written: Any, at path: String = "") -> String? {
        switch (given, written) {
        case let (given as [String: Any], written as [String: Any]):
            for key in Set(given.keys).union(written.keys).sorted() {
                guard let left = given[key], let right = written[key] else { return path + "/" + key }
                if let difference = firstDifference(left, right, at: path + "/" + key) { return difference }
            }
            return nil
        case let (given as [Any], written as [Any]):
            guard given.count == written.count else { return path }
            return zip(given, written).enumerated().lazy.compactMap { index, pair in
                firstDifference(pair.0, pair.1, at: path + "/\(index)")
            }.first
        default:
            return (given as? NSObject) == (written as? NSObject) ? nil : (path.isEmpty ? "/" : path)
        }
    }
}

/// A key of any name, to read a `kind` and what goes with it.
struct SkinDataKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }

    init(_ name: String) {
        stringValue = name
    }

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        nil
    }
}

extension HexColor {
    /// `#RRGGBB`, upper case.
    var hexString: String { String(format: "#%06X", value) }

    init(hexString: String) throws {
        let digits = hexString.dropFirst()
        guard hexString.first == "#", digits.count == 6, let value = UInt32(digits, radix: 16) else {
            throw SkinDataError.invalidColor(hexString)
        }
        self.init(value)
    }
}

extension KeyedEncodingContainer {
    mutating func encode(color: HexColor, forKey key: Key) throws {
        try encode(color.hexString, forKey: key)
    }
}

extension KeyedDecodingContainer {
    func decodeColor(forKey key: Key) throws -> HexColor {
        try HexColor(hexString: decode(String.self, forKey: key))
    }
}
