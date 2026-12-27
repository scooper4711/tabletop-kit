import ArtExtractionTestSupport
import Foundation
import Testing
@testable import ArtPieces

@Suite("Copying pieces")
struct ArtPieceCopierTests {
    @Test("A piece is copied with its own finish and largest side, and a missing or unreadable one is listed")
    func copies() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ArtPieces-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let packs = folder.appendingPathComponent("packs")
        try writePNG(try columns([Pixel(200, 40, 40, 255)], width: 100, height: 50),
                     to: packs.appendingPathComponent("gui/Plate.PNG"))
        try Data("no picture".utf8).write(to: packs.appendingPathComponent("gui/broken.png"))
        let painted = ArtPiece(name: "painted", packPath: "gui/plate.png")
        let shading = ArtPiece(name: "shading", packPath: "gui/plate.png", finish: .shading, largestSide: 40)
        let broken = ArtPiece(name: "broken", packPath: "gui/broken.png")
        let absent = ArtPiece(name: "absent", packPath: "elsewhere/plate.png")
        let missing = try ArtPieceCopier.copy([painted, shading, broken, absent], from: packs, to: folder)
        #expect(missing == [broken, absent])
        let plate = try #require(readPNG(folder.appendingPathComponent("painted.png")))
        #expect(plate.width == 100 && stored(plate, column: 50).red > 190)
        let shade = try #require(readPNG(folder.appendingPathComponent("shading.png")))
        let gray = stored(shade, column: 20)
        #expect(shade.width == 40 && shade.height == 20)
        #expect(abs(gray.red - 128) <= 2 && gray.red == gray.blue)
    }

    /// The copies are stored and shipped, so their sizes must not change unseen.
    @Test("A piece from a turned photo is stored upright, at its largest side")
    func copiesATurnedPhoto() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ArtPieces-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try photo(width: 400, height: 200, isTurned: true).write(to: folder.appendingPathComponent("plate.jpg"))
        let piece = ArtPiece(name: "upright", packPath: "plate.jpg", largestSide: 100)
        #expect(try ArtPieceCopier.copy([piece], from: folder, to: folder).isEmpty)
        let copy = try #require(readPNG(folder.appendingPathComponent("upright.png")))
        #expect(pixelSize(copy) == CGSize(width: 50, height: 100))
    }
}
