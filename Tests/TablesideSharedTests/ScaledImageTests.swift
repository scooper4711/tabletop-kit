import ArtExtractionTestSupport
import Foundation
import ImageIO
import TablesideShared
import Testing

@Suite("Pictures scaled to the size they're needed at")
struct ScaledImageTests {
    @Test("The longer side is capped, and the shape stays")
    func capsTheLongerSide() throws {
        let wide = try #require(ScaledImage.image(from: photo(width: 400, height: 200), maxPixels: 100))
        #expect(pixelSize(wide) == CGSize(width: 100, height: 50))
        let tall = try #require(ScaledImage.image(from: photo(width: 200, height: 400), maxPixels: 100))
        #expect(pixelSize(tall) == CGSize(width: 50, height: 100))
    }

    @Test("A small picture keeps its size")
    func neverScalesUp() throws {
        let small = try #require(ScaledImage.image(from: photo(width: 40, height: 20), maxPixels: 100))
        #expect(pixelSize(small) == CGSize(width: 40, height: 20))
    }

    @Test("A photo turned by its camera stands upright")
    func turnsAPhoto() throws {
        let turned = try #require(
            ScaledImage.image(from: photo(width: 400, height: 200, isTurned: true), maxPixels: 100))
        #expect(pixelSize(turned) == CGSize(width: 50, height: 100))
    }

    @Test("A file and an image source give the same picture as the data")
    func readsFilesAndSources() throws {
        let data = photo(width: 400, height: 200, isTurned: true)
        let file = FileManager.default.temporaryDirectory.appending(path: "ScaledImage-\(UUID()).jpg")
        try data.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
        #expect(ScaledImage.image(at: file, maxPixels: 100).map(pixelSize) == CGSize(width: 50, height: 100))
        #expect(ScaledImage.image(from: source, maxPixels: 100).map(pixelSize) == CGSize(width: 50, height: 100))
    }

    @Test("Something that isn't a picture gives nothing")
    func readsNothing() {
        #expect(ScaledImage.image(from: Data("no picture".utf8), maxPixels: 100) == nil)
        #expect(ScaledImage.image(from: Data(), maxPixels: 100) == nil)
        #expect(ScaledImage.image(at: URL(filePath: "/nowhere/at-all.png"), maxPixels: 100) == nil)
    }
}
