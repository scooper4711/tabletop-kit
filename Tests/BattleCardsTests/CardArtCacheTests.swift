import Foundation
import Testing
@testable import BattleCards

@Suite("The card art read from files")
struct CardArtCacheTests {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("CardArt-\(UUID())")

    private func write(_ name: String, side: Int) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        try writePNG(side: side, to: url)
        return url
    }

    @Test("A piece is read once, and each file is its own")
    func reads() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let cache = CardArtCache()
        let small = try write("small.png", side: 4)
        let large = try write("large.png", side: 8)
        let first = try #require(cache.image(at: small))
        #expect(cache.image(at: small) === first && cache.image(at: large)?.width == 8)
    }

    @Test("A missing piece is found once it is there")
    func missing() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let cache = CardArtCache()
        #expect(cache.image(at: folder.appendingPathComponent("late.png")) == nil)
        #expect(cache.image(at: try write("late.png", side: 4)) != nil)
    }
}
