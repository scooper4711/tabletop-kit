import Foundation
import Testing
@testable import TablesideShared

@Suite("Finding a package's resource bundle")
struct PackageBundleTests {
    @Test("It is found under the package's identity or its name", arguments: ["tabletop-kit", "TabletopKit"])
    func finds(package: String) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let made = folder.appendingPathComponent("\(package)_Drawings.bundle")
        try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let elsewhere = folder.appendingPathComponent("elsewhere")
        let found = try #require(PackageBundle.find("Drawings", in: [elsewhere, folder]))
        #expect(found.bundleURL.lastPathComponent == made.lastPathComponent)
        #expect(PackageBundle.find("Other", in: [folder]) == nil)
    }

    @Test("Without the bundle there is none, and nothing stops")
    func missing() {
        #expect(PackageBundle.find("NoSuchModule", besideCodeOf: Marker.self) == nil)
    }
}

private final class Marker {}
