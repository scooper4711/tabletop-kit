import ArtExtractionTestSupport
import Foundation
import Testing

/// That the folders go away with the process can't be tested from inside it: count `TabletopKitTests-*` in the
/// temporary directory before and after a run.
struct TemporaryFolderTests {
    @Test func everyFolderIsNewAndInTheProcessesOwn() async throws {
        let folders = await withTaskGroup(of: URL.self) { group in
            for _ in 0..<20 { group.addTask { temporaryFolder() } }
            return await group.reduce(into: []) { $0.append($1) }
        }

        #expect(Set(folders).count == 20)
        let parents = Set(folders.map { $0.deletingLastPathComponent() })
        #expect(parents.count == 1)
        #expect(parents.allSatisfy { $0.lastPathComponent.hasPrefix("TabletopKitTests-") })
        for folder in folders {
            #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
        }
    }
}
