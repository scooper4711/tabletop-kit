import ArtPieces
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
@testable import PaintedSkins

/// A folder of pieces drawn here, gray squares by name. No Rexard art is in this repository.
struct TestArt {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("SkinArt-\(UUID())")

    init(_ names: some Sequence<String> = SkinTable.allPieces) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in names { try add(name) }
    }

    func add(_ name: String) throws {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(data: nil, width: 60, height: 40, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw CocoaError(.featureUnsupported) }
        context.setFillColor(CGColor(colorSpace: space, components: [0.502, 0.502, 0.502, 1])!)
        context.fill(CGRect(x: 0, y: 0, width: 60, height: 40))
        guard let image = context.makeImage(),
              let file = CGImageDestinationCreateWithURL(folder.appendingPathComponent(name + ".png") as CFURL,
                                                         UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(file, image, nil)
        CGImageDestinationFinalize(file)
    }

    func remove() {
        try? FileManager.default.removeItem(at: folder)
    }
}

extension SkinTable {
    /// The table with every group an app can opt into.
    var withAllGroups: SkinTable { SkinGroup.allCases.reduce(self) { $0.adding($1) } }

    static let painted: [SkinTable] = [.parchment, .starship]
    static var allPieces: Set<String> {
        Set((SkinArtManifest.pieces + SkinGroup.allCases.flatMap(\.pieces)).map(\.name))
    }
}
