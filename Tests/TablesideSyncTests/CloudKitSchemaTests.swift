import CloudKit
import CoreLocation
import Foundation
import SharedLibraries
import TablesideSyncTestSupport
import Testing
@testable import TablesideSync

/// The kit's schema file says what the shared library writes to iCloud (tabletop-kit#317), and the helper the apps'
/// tests use for theirs reads and describes schemas.
@Suite struct CloudKitSchemaTests {
    private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// Sees only the fields the records set, so `fillWithEveryKind` must give every optional field a value.
    @Test func theSuitesContainerHoldsWhatTheLibraryWrites() throws {
        let device = TestDevice()
        let library = try device.library()
        try device.fillWithEveryKind(library)
        let picture = CloudPictureStore.record(named: "goblin.png", file: device.root.appending(path: "goblin.png"))
        let written = CloudKitSchema(describing: try device.serverRecords(of: library) + [picture])
        let file = root.appending(path: "Resources/CloudKit/iCloud.io.github.scooper4711.tableside.ckdb")
        #expect(try CloudKitSchema(contentsOf: file) == written)
        #expect(written.types.count == SyncKind.allCases.count + 1)
    }

    @Test func noOtherFileMakesRecords() throws {
        #expect(try CloudKitSchema.filesMakingRecords(in: root.appending(path: "Sources"))
            == ["LibraryRecordCoder.swift", "CloudPictureStore.swift"])
    }

    @Test func readsAnExportWithoutWhatAppleAdds() throws {
        let schema = try schema("""
        DEFINE SCHEMA
            // A comment (with a RECORD TYPE Ghost (x INT64); in it)
            RECORD TYPE Character (
                "___createTime" TIMESTAMP,
                portrait        ASSET,
                scores          LIST<INT64>,
                wealth          BYTES QUERYABLE SORTABLE,
                GRANT WRITE TO "_creator",
                GRANT READ TO "_world"
            );
            RECORD TYPE Users (
                roles           LIST<INT64>
            );
        """)
        #expect(schema.types == ["Character": ["portrait": "ASSET", "scores": "LIST<INT64>", "wealth": "BYTES"]])
    }

    @Test func readsAFileWithoutTypesAndRefusesOneWithoutASchema() throws {
        #expect(try schema("DEFINE SCHEMA\n    // Documents only.\n").types.isEmpty)
        #expect(throws: CocoaError.self) { try schema("RECORD TYPE Note (title STRING);") }
    }

    @Test func namesEveryKindOfValue() {
        let record = CKRecord(recordType: "Thing")
        record["text"] = "a"
        record["bytes"] = Data([1])
        record["date"] = Date.now
        record["whole"] = Int64(1)
        record["part"] = 1.5
        record["place"] = CLLocation(latitude: 1, longitude: 1)
        record["owner"] = CKRecord.Reference(record: CKRecord(recordType: "Thing"), action: .none)
        record["names"] = ["a", "b"]
        #expect(CloudKitSchema(describing: [record]).types["Thing"] == [
            "text": "STRING", "bytes": "BYTES", "date": "TIMESTAMP", "whole": "INT64", "part": "DOUBLE",
            "place": "LOCATION", "owner": "REFERENCE", "names": "LIST<STRING>"
        ])
    }

    private func schema(_ text: String) throws -> CloudKitSchema {
        let folder = TestDevice().root
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "test.ckdb")
        try text.write(to: file, atomically: true, encoding: .utf8)
        return try CloudKitSchema(contentsOf: file)
    }
}
