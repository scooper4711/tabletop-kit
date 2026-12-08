import ArtPieces
import CoreGraphics
import Foundation
@testable import PaintedSkins

/// A catalog that uses every kind, middle and shape with values other than the defaults: the golden file other
/// platforms' readers check themselves against (`Fixtures/skin-format.json`).
enum SkinDataFixture {
    static let catalog = SkinCatalog(tables: [parchment, starship], extraPieces: ["fixture-icon"],
                                     extraPiecesBySkin: [.starship: ["fixture-starship-icon"]])

    /// The face that sets every field to something other than its default.
    static let everyField: SkinFace = {
        var tinted = SkinLayer(.tinted("fixture-row", standard: 0x5A1312), caps: .init(horizontal: 0.3, vertical: 0.25),
                               tallest: 80, middle: .tiled)
        tinted = tinted.reaching(.init(top: 0.1, bottom: 0.2, sides: 0.3)).cut(to: .hexagon).shaded(by: 1.5)
        var face = SkinFace([tinted], ground: 0x5A1312, ink: SkinInk(primary: 0xFFF4DC, secondary: 0xDCC8AA,
                                                                     accent: 0xDDBC75))
        face.front = [SkinLayer(.piece("fixture-front"), middle: .covering).cut(to: .circle).shaded(by: 0.8)]
        face.otherInks = [.only(0x1C1006), .only(0xFFFFFF), .only(0x000000)]
        face.contentOffset = 3
        face.wordsArea = CGRect(x: 17, y: 10, width: 84, height: 96)
        face.isTextShadowed = true
        face.runsUnderSafeArea = true
        face.shape = .plate
        var frame = SkinFrame(edge: .ring(SkinLayer(.shaded("fixture-ring", 0x223344), caps: .all(0.2))),
                              narrowEdge: .outline(0xDDBC75, thickness: 2))
            .with(.studs("fixture-stud"), size: CGSize(width: 24, height: 20)).reaching(6)
        frame.inset = 18
        frame.narrowInset = 10
        face.frame = frame
        return face
    }()

    private static let parchment = SkinTable(id: .parchment, faces: [
        .row: everyField,
        .panel: {
            var face = SkinFace([SkinLayer(.color(0x112233, opacity: 0.5)), SkinLayer(.line(0x445566, thickness: 1.5))],
                                ground: 0x112233, ink: .only(0xFFFFFF))
            face.shape = .banner
            face.frame = SkinFrame(edge: .rails("fixture-rail", isUpright: true, thickness: 12), narrowEdge: .none)
                .with(.studsInside("fixture-stud-inside"), size: CGSize(width: 10, height: 10))
            return face
        }(),
        .chip: {
            var face = SkinFace([SkinLayer(.tintedOutline(standard: 0x778899, thickness: 2)),
                                 SkinLayer(.outline(0x99AABB, thickness: 3))], ground: 0x778899, ink: .only(0x000000))
            face.frame = SkinFrame(edge: .none, narrowEdge: .none)
            return face
        }()
    ])

    private static let starship = SkinTable(id: .starship, faces: [
        .row: {
            var face = SkinFace([SkinLayer(.piece("fixture-plate"))], ground: 0x0A2A3A, ink: .only(0xE0F8FF))
            face.frame = SkinFrame(edge: .none, narrowEdge: .none)
                .with(.mirrored("fixture-bracket"), size: CGSize(width: 16, height: 16))
            return face
        }(),
        SkinSlot(rawValue: "fixtureAppSlot"): {
            var face = SkinFace([SkinLayer(.piece("fixture-app"))], ground: 0x0A2A3A, ink: .only(0xE0F8FF))
            face.frame = SkinFrame(edge: .outline(0x3C9DAC, thickness: 1), narrowEdge: .none)
                .with(.each(["fixture-tl", "fixture-tr", "fixture-bl", "fixture-br"]),
                      size: CGSize(width: 12, height: 14))
            return face
        }()
    ])

    /// Every face of a catalog's tables.
    static func faces(of catalog: SkinCatalog) -> [SkinFace] {
        catalog.tables.values.flatMap(\.faces.values)
    }

    /// Every layer, the rings' included.
    static func layers(of catalog: SkinCatalog) -> [SkinLayer] {
        faces(of: catalog).flatMap { face in
            face.layers + face.front + [face.frame?.edge, face.frame?.narrowEdge].compactMap { edge in
                if case .ring(let layer) = edge { return layer }
                return nil
            }
        }
    }

    static func edges(of catalog: SkinCatalog) -> [SkinFrame.Edge] {
        faces(of: catalog).compactMap(\.frame).flatMap { [$0.edge, $0.narrowEdge] }
    }

    static func corners(of catalog: SkinCatalog) -> [SkinFrame.Corners] {
        faces(of: catalog).compactMap(\.frame?.corners)
    }

    /// The file the tests compare with, rewritten when `UPDATE_SKIN_FIXTURES` is set.
    static func fixture(_ name: String) -> URL {
        URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures/\(name)")
    }
}

// Each switch below has no default, so a new case doesn't compile until it is named here, and then the coverage test
// fails until the fixture uses it.

enum PaintKind: CaseIterable {
    case piece, shaded, tinted, color, line, tintedOutline, outline

    init(_ paint: SkinLayer.Paint) {
        switch paint {
        case .piece: self = .piece
        case .shaded: self = .shaded
        case .tinted: self = .tinted
        case .color: self = .color
        case .line: self = .line
        case .tintedOutline: self = .tintedOutline
        case .outline: self = .outline
        }
    }
}

enum EdgeKind: CaseIterable {
    case none, ring, rails, outline

    init(_ edge: SkinFrame.Edge) {
        switch edge {
        case .none: self = .none
        case .ring: self = .ring
        case .rails: self = .rails
        case .outline: self = .outline
        }
    }
}

enum CornersKind: CaseIterable {
    case none, studs, studsInside, mirrored, each

    init(_ corners: SkinFrame.Corners) {
        switch corners {
        case .none: self = .none
        case .studs: self = .studs
        case .studsInside: self = .studsInside
        case .mirrored: self = .mirrored
        case .each: self = .each
        }
    }
}
