import ArtPieces
import CoreGraphics
import Foundation
import Testing
@testable import PaintedSkins

/// The arithmetic another platform's reader ports by hand, worked by the kit (`Fixtures/skin-vectors.json`).
@Suite("Skin vectors")
struct SkinVectorTests {
    @Test("The vectors' file is what the kit works out, byte for byte")
    func golden() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let written = try encoder.encode(Self.vectors)
        let url = SkinDataFixture.fixture("skin-vectors.json")
        if ProcessInfo.processInfo.environment["UPDATE_SKIN_FIXTURES"] != nil { try written.write(to: url) }
        #expect(try Data(contentsOf: url) == written)
    }

    @Test("A tint picks a readable ink when the face has one")
    func readableInks() {
        for tint in Self.vectors.tints {
            #expect(tint.contrast >= Contrast.readable)
        }
    }

    static let colors: [HexColor] = [0xFFFFFF, 0x000000, 0x5A1312, 0xDDBC75, 0x808080, 0x1F76A0, 0x0A2A3A]

    /// Contrast is rounded: no math library promises `pow`'s last digit, so readers compare within 1e-6.
    static func rounded(_ ratio: Double) -> Double {
        (ratio * 1e6).rounded() / 1e6
    }

    static let vectors = Vectors(
        constants: Constants(narrowWidth: SkinFrame.narrowWidth, readable: Contrast.readable),
        contrast: colors.flatMap { first in
            colors.map {
                ContrastVector(first: first.hexString, second: $0.hexString, ratio: rounded(Contrast.ratio(first, $0)))
            }
        },
        scaled: [0x5A1312, 0xDDBC75, 0xFFFFFF, 0x000000, 0x1F76A0].flatMap { (color: HexColor) in
            [0, 0.5, 0.72, 1, 1.06, 1.5, 3].map {
                ScaledVector(color: color.hexString, factor: $0, result: color.scaled(by: $0).hexString)
            }
        },
        tints: ([nil] + colors).map { tint in
            let face = SkinDataFixture.everyField
            let skinTint = tint.map(SkinTint.color) ?? .standard
            let ink = face.ink(skinTint)
            return TintVector(skin: "parchment", slot: "row", tint: tint?.hexString,
                                ground: face.ground(skinTint).hexString, ink: ink,
                                contrast: rounded(face.leastContrast(skinTint)))
        },
        slices: slices)

    private static var slices: [SliceVector] {
        let pieces = [CGSize(width: 400, height: 100), CGSize(width: 120, height: 300)]
        let views = [CGSize(width: 500, height: 50), CGSize(width: 20, height: 50), CGSize(width: 300, height: 2000),
                     .zero]
        let caps = [SkinLayer.Caps.all(0.3), .init(horizontal: 0, vertical: 0.2), .none]
        return pieces.flatMap { piece in views.flatMap { view in caps.flatMap { cap in
            [CGFloat.infinity, 50].map { tallest in
                let slice = SkinSlice(piece: piece, view: view,
                                      layer: SkinLayer(.piece("piece"), caps: cap, tallest: tallest))
                return SliceVector(piece: SkinDataSize(piece), view: SkinDataSize(view), caps: cap,
                                     tallest: tallest.isFinite ? tallest : nil, scale: slice.scale,
                                     capsInPoints: SkinDataSize(slice.caps))
            }
        } } }
    }
}

/// The vectors' file.
struct Vectors: Encodable {
    let constants: Constants
    let contrast: [ContrastVector]
    let scaled: [ScaledVector]
    let tints: [TintVector]
    let slices: [SliceVector]
}

/// Numbers a reader needs that are in the code, not in the catalog.
struct Constants: Encodable {
    /// Below this width a frame is its `narrowEdge`, with `narrowInset` and no corners.
    let narrowWidth: CGFloat
    /// The contrast text needs: the first of a face's `ink` and `otherInks` that reaches it wins.
    let readable: Double
}

struct ContrastVector: Encodable {
    let first: String
    let second: String
    let ratio: Double
}

struct ScaledVector: Encodable {
    let color: String
    let factor: Double
    let result: String
}

/// The ground and ink a fixture face gives a tint (null: the face's own), and the ink's least contrast on it.
struct TintVector: Encodable {
    let skin: String
    let slot: String
    let tint: String?
    let ground: String
    let ink: SkinInk
    let contrast: Double

    private enum CodingKeys: String, CodingKey {
        case skin, slot, tint, ground, ink, contrast
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(skin, forKey: .skin)
        try container.encode(slot, forKey: .slot)
        try container.encode(tint, forKey: .tint)
        try container.encode(ground, forKey: .ground)
        try container.encode(ink, forKey: .ink)
        try container.encode(contrast, forKey: .contrast)
    }
}

/// How a piece of `piece` pixels fits a view of `view` points: pixels per point and the caps in points.
struct SliceVector: Encodable {
    let piece: SkinDataSize
    let view: SkinDataSize
    let caps: SkinLayer.Caps
    let tallest: CGFloat?
    let scale: CGFloat
    let capsInPoints: SkinDataSize

    private enum CodingKeys: String, CodingKey {
        case piece, view, caps, tallest, scale, capsInPoints
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(piece, forKey: .piece)
        try container.encode(view, forKey: .view)
        try container.encode(caps, forKey: .caps)
        try container.encode(tallest, forKey: .tallest)
        try container.encode(scale, forKey: .scale)
        try container.encode(capsInPoints, forKey: .capsInPoints)
    }
}
