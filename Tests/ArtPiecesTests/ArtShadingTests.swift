import CoreGraphics
import Testing
@testable import ArtPieces

@Suite("Shading and tinting a piece")
struct ArtShadingTests {
    /// Whether two values are the same but for rounding.
    func near(_ first: Int, _ second: Int, by most: Int = 2) -> Bool { abs(first - second) <= most }

    @Test("A piece of one color comes out mid gray, however dark it was", arguments: [20, 120, 240])
    func flatPiece(level: Int) throws {
        let image = try columns([Pixel(level, level, level, 255), Pixel(level, level, level, 255)])
        let gray = stored(try #require(ArtShading.shading(of: image)), column: 1)
        #expect(near(gray.red, 128) && near(gray.green, 128) && near(gray.blue, 128) && gray.alpha == 255)
    }

    @Test("Brighter and darker parts stay so, held within limits")
    func limits() throws {
        let image = try columns([Pixel(0, 0, 0, 255), Pixel(60, 60, 60, 255), Pixel(60, 60, 60, 255),
                                 Pixel(255, 255, 255, 255)])
        let shading = try #require(ArtShading.shading(of: image))
        #expect(near(stored(shading, column: 0).red, 32))
        #expect(near(stored(shading, column: 3).red, 242))
        #expect(stored(shading, column: 1).red < 128)
    }

    @Test("Alpha survives both, and nothing shows where a piece is clear")
    func alpha() throws {
        let image = try columns([Pixel(90, 90, 90, 255), Pixel(90, 90, 90, 128), Pixel(0, 0, 0, 0)])
        let shading = try #require(ArtShading.shading(of: image))
        let red = try #require(ArtShading.tinted(shading, with: 0xFF0000))
        for result in [shading, red] {
            #expect((0..<3).map { stored(result, column: $0).alpha } == [255, 128, 0])
        }
        let clear = stored(red, column: 2)
        #expect(clear.red == 0 && clear.green == 0 && clear.blue == 0)
        #expect(near(stored(red, column: 1).red, 128))
    }

    @Test("Faint pixels don't count toward the average brightness")
    func faintPixels() throws {
        let image = try columns([Pixel(60, 60, 60, 255), Pixel(255, 255, 255, 20), Pixel(255, 255, 255, 20)])
        #expect(near(stored(try #require(ArtShading.shading(of: image)), column: 0).red, 128))
    }

    @Test("A tint of mid gray shading is the color", arguments: [0xB3261E, 0x1F5FAF, 0xFFFFFF, 0x000000] as [UInt32])
    func tintIsTheColor(value: UInt32) throws {
        let tinted = stored(try #require(ArtShading.tinted(try columns([Pixel(128, 128, 128, 255)]),
                                                           with: HexColor(value))), column: 0)
        #expect(near(tinted.red, Int(value >> 16)) && near(tinted.green, Int(value >> 8) & 0xFF)
            && near(tinted.blue, Int(value) & 0xFF))
    }

    @Test("Darker shading shades the color and lighter lifts it toward white")
    func shades() throws {
        let shading = try columns([Pixel(64, 64, 64, 255), Pixel(128, 128, 128, 255), Pixel(220, 220, 220, 255)])
        let tinted = try #require(ArtShading.tinted(shading, with: 0x4060A0))
        let reds = (0..<3).map { stored(tinted, column: $0).red }
        #expect(reds[0] < reds[1] && reds[1] < reds[2])
        let blues = (0..<3).map { stored(tinted, column: $0).blue }
        #expect(blues[0] < blues[1] && blues[1] < blues[2])
    }
}
