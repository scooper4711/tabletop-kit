import ArtExtraction
import Foundation
@testable import SharedLibraries
import Testing

/// Two devices that read the same PDFs with different versions of the kit know the same art under the same ID, but
/// one has its name as "Smalldragon" and the other as "Small Dragon" (#282). They have to settle on one name.
@Suite("Two devices with a name spaced differently")
struct SyncNameSpacingTests {
    let devices: SyncedDevices

    init() throws {
        devices = try SyncedDevices()
    }

    /// The names in both libraries after syncing; `exchange` fails when the devices don't come to rest, or differ.
    private func settledNames() throws -> [String] {
        try devices.exchange()
        return try devices.firstLibrary.artEntries().map(\.name) + devices.secondLibrary.artEntries().map(\.name)
    }

    /// Gives `library` the art, named `name`, as each of `sources` prints it.
    private func add(_ name: String, printedIn sources: [String], to library: SharedLibrary) throws {
        try library.write { writer in
            for source in sources { try SyncFixture.addSource(source, to: writer) }
            var entry = SyncFixture.entry(sources.map { .init(.pawn, key(in: $0), $0) })
            entry.name = name
            try writer.merge(entry)
        }
    }

    private func key(in source: String) -> UUID {
        ArtKey.nameBasedUUID(source)
    }

    @Test("They settle, however many PDFs print the art", arguments: [["one"], ["one", "two"],
                                                                     ["one", "two", "three"]])
    func settles(sources: [String]) throws {
        try add("Smalldragon", printedIn: sources, to: devices.firstLibrary)
        try add("Small Dragon", printedIn: sources, to: devices.secondLibrary)
        let names = try settledNames()
        #expect(names.count == 2 && Set(names).count == 1)
    }

    @Test("They settle when each device has a PDF that the other lacks")
    func settlesAcrossDifferentPDFs() throws {
        try add("Smalldragon", printedIn: ["one", "two"], to: devices.firstLibrary)
        try add("Small Dragon", printedIn: ["two", "three"], to: devices.secondLibrary)
        let names = try settledNames()
        #expect(names.count == 2 && Set(names).count == 1)
    }

    @Test("They settle when they were in step before one of them got the new name")
    func settlesAfterALaterRename() throws {
        try add("Smalldragon", printedIn: ["one", "two"], to: devices.firstLibrary)
        try devices.exchange()
        try add("Small Dragon", printedIn: ["two", "three"], to: devices.secondLibrary)
        let names = try settledNames()
        #expect(names.count == 2 && Set(names).count == 1)
    }
}
