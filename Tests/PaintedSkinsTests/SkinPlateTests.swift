#if os(macOS)
import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

extension SkinComponentTests {
    @Test("A row in an app's color is that color inside, and empty outside its shape")
    func rowColor() throws {
        try withSkins { (skin: Skin) throws in
            let row = Color.clear.skinRow(.waiting, look: .banner, tint: .color(0x2E4450)) { $0 }
                .background(HexColor(0xFF00FF).color).environment(\.skin, skin)
            let size = CGSize(width: 200, height: 40)
            #expect(try difference(row, size: size, from: 0x2E4450) < 0.03)
            let corner = CGPoint(x: 0.005, y: 0.97)
            #expect(try difference(row, size: size, at: corner, from: 0xFF00FF) < 0.03)
        }
    }

    @Test("A tinted outline follows the tint, at the layer's shade, and a fixed one doesn't")
    func outline() throws {
        let edge = CGPoint(x: 0.5, y: 0.03)
        for (paint, expected) in [(.tintedOutline(standard: 0x000000, thickness: 6), 0x403020),
                                  (.outline(0x3366CC, thickness: 6), 0x3366CC)]
            as [(SkinLayer.Paint, HexColor)] {
            let view = SkinFaceView([SkinLayer(paint).cut(to: .plate).shaded(by: 0.5)], tint: .color(0x806040))
                .background(.white)
            #expect(try difference(view, at: edge, from: expected) < 0.03)
            #expect(try difference(view, from: 0xFFFFFF) < 0.03)
        }
    }

    @Test("A popover's content gets the ground's ink, and the app's own drawing in Flat")
    func popover() throws {
        let ink = Color.black.skinPopover { $0.overlay(HexColor(0x3366CC).color) }
        #expect(try difference(ink, from: 0x3366CC) < 0.03)
        try withSkins { (skin: Skin) throws in
            let face = try #require(skin.face(.popover))
            let painted = Rectangle().skinPopover { _ in Color.white }.environment(\.skin, skin)
            #expect(try difference(painted, from: face.ink.primary) < 0.03)
        }
    }
}
#endif
