import CloudKit
import CoreLocation
import Foundation

/// Record types with their fields and the kinds of value these hold, by the schema language's names: read from a
/// schema file, or from records an app's coder made. An app's test compares the two, so its file in
/// `Resources/CloudKit` says what its code writes to iCloud. Before an upload that file is compared with iCloud's
/// Production database, where a type or a field that is missing never syncs (docs/specs/library-sync, "Schema files").
public struct CloudKitSchema: Equatable {
    /// Each record type's fields, by name, with the kind of their values, such as `INT64`.
    public let types: [String: [String: String]]

    /// The schema in `file`, in the form `cktool export-schema` prints. Apple's own `Users` type, system fields,
    /// indexes and grants are left out.
    public init(contentsOf file: URL) throws {
        let text = try String(contentsOf: file, encoding: .utf8).replacing(#///[^\n]*/#, with: "")
        guard text.contains("DEFINE SCHEMA") else { throw CocoaError(.fileReadCorruptFile, userInfo: [
            NSFilePathErrorKey: file.path, NSLocalizedDescriptionKey: "\(file.lastPathComponent) defines no schema"
        ]) }
        var types: [String: [String: String]] = [:]
        for type in text.matches(of: #/RECORD TYPE (\w+)\s*\((.*?)\);/#.dotMatchesNewlines()) where type.1 != "Users" {
            var fields: [String: String] = [:]
            for field in type.2.matches(of: #/^\s*(\w+)\s+([A-Z0-9<>]+)/#.anchorsMatchLineEndings())
            where field.1 != "GRANT" {
                fields[String(field.1)] = String(field.2)
            }
            types[String(type.1)] = fields
        }
        self.types = types
    }

    /// The schema `records` need. It knows only the fields they set: pass records with every optional field set, and
    /// one of each kind where a value can go up in either of two fields.
    public init(describing records: [CKRecord]) {
        var types: [String: [String: String]] = [:]
        for record in records {
            for key in record.allKeys() {
                types[record.recordType, default: [:]][key] = Self.kind(of: record[key])
            }
        }
        self.types = types
    }

    /// The names of the Swift files under `folder` that make records. A test expects exactly the coders it covers,
    /// so a new one, with a new type, can't be forgotten.
    public static func filesMakingRecords(in folder: URL) throws -> Set<String> {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" } ?? []
        return Set(try files.filter {
            try String(contentsOf: $0, encoding: .utf8).contains(#/(CKRecord|\.init)\(\s*recordType:/#)
        }.map(\.lastPathComponent))
    }

    private static func kind(of value: Any?) -> String {
        switch value {
        case is String: "STRING"
        case is Data: "BYTES"
        case is Date: "TIMESTAMP"
        case is CKAsset: "ASSET"
        case is CKRecord.Reference: "REFERENCE"
        case is CLLocation: "LOCATION"
        case let number as NSNumber: CFNumberIsFloatType(number) ? "DOUBLE" : "INT64"
        case let list as [Any]: "LIST<\(kind(of: list.first))>"
        default: "a kind this doesn't know: \(String(describing: value))"
        }
    }
}
