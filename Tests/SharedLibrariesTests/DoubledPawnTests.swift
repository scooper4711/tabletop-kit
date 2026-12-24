import ArtExtraction
import ArtExtractionTestSupport
import CoreGraphics
import Foundation
@testable import SharedLibraries
import Testing

/// A pawn printed twice in one PDF, its name once on one line and once on two. Readers before #282 joined the second
/// name's words, so they listed two pawns; now it's one, printed twice. A document may hold either print's key.
@Suite("A pawn printed twice, once with its name on two lines")
struct DoubledPawnTests {
    let folder = temporaryFolder()

    /// The PDF as it's read now, or, when `joined`, as before. `secondPicture` is the digest of the second print's
    /// picture when the PDF embeds it again in another file.
    private func reading(joined: Bool, secondPicture: String? = nil) throws -> PreparedArt {
        let pawns = [("SMALL DRAGON", 20), ("SMALL\nDRAGON", 320)].map { name, left in
            DrawnPawn(rect: CGRect(x: left, y: 600, width: 81, height: 138), art: artImage(variant: 0), name: name)
        }
        let read = try ArtLibrary.prepare(writePawnPDF(pawns, named: "\(UUID()).pdf", in: folder))
        var extraction = read.extraction
        let first = try #require(extraction.pawns.first)
        #expect(extraction.pawns.map(\.name) == ["Small Dragon"] && first.copies == 2)
        if joined {
            var second = first
            second.name = "Smalldragon"
            second.front.rect.origin.x += 300
            if let secondPicture {
                second.fingerprint = ArtFingerprint(imageDigests: [secondPicture],
                                                    thumbnail: first.fingerprint.thumbnail)
            }
            extraction.pawns = [first, second]
        }
        return PreparedArt(file: read.file, title: "Test Box", digest: "box", byteCount: read.byteCount,
                           extraction: extraction)
    }

    private func keys(of reading: PreparedArt) -> [UUID] {
        ArtKey.keys(for: reading.extraction.pawns.map { pawn in
            ArtKeyInput(sourceID: reading.digest, name: pawn.name, size: pawn.size, fingerprint: pawn.fingerprint,
                        face: pawn.front)
        })
    }

    /// The names the art answering to `keys` has: in a library that read the PDF before and reads it again, and in a
    /// new one.
    private func names(answeringTo keys: [UUID], before: PreparedArt) throws -> (again: [String?], new: [String?]) {
        let now = try reading(joined: false)
        let known = try SharedLibrary(folder: folder.appending(path: "Known"), app: .pawnShop)
        try known.commit(before, location: .kept)
        #expect(try known.artEntries().count == 1)
        try known.connection().run("UPDATE sources SET readerVersion = 0")
        try known.commit(now, location: .kept)
        let new = try SharedLibrary(folder: folder.appending(path: "New"), app: .pawnShop)
        try new.commit(now, location: .kept)
        return (try keys.map { try known.artEntry(id: $0)?.name }, try keys.map { try new.artEntry(id: $0)?.name })
    }

    @Test("Both prints of one picture file have one key, and it keeps answering")
    func onePictureFile() throws {
        let before = try reading(joined: true)
        let keys = keys(of: before)
        #expect(keys.count == 2 && keys[0] == keys[1])
        let names = try names(answeringTo: keys, before: before)
        #expect(names.again == ["Small Dragon", "Small Dragon"])
        #expect(names.new == ["Small Dragon", "Small Dragon"])
    }

    /// A known limit, for #284 to settle: only the first print is kept, so the second one's key is lost.
    @Test("The second of two picture files loses its key")
    func twoPictureFiles() throws {
        let before = try reading(joined: true, secondPicture: "another file")
        let keys = keys(of: before)
        #expect(keys.count == 2 && keys[0] != keys[1])
        let names = try names(answeringTo: keys, before: before)
        #expect(names.again == ["Small Dragon", nil])
        #expect(names.new == ["Small Dragon", nil])
    }
}
