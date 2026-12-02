import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Copies pieces from the user's Rexard packs into an app's folder, each scaled, patched and finished as it asks.
public enum ArtPieceCopier {
    /// Copies every piece found under `packs` into `folder` as `<name>.png`; returns the pieces it couldn't find.
    @discardableResult
    public static func copy(_ pieces: [ArtPiece], from packs: URL, to folder: URL) throws -> [ArtPiece] {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var missing: [ArtPiece] = []
        for piece in pieces {
            guard let source = find(piece.packPath, in: packs), let image = image(of: piece, at: source) else {
                missing.append(piece)
                continue
            }
            try write(image, to: folder.appendingPathComponent(piece.name + ".png"))
        }
        return missing
    }

    /// The file at `path` under `root`, matching each part of the path without regard to case, as the packs mix
    /// ".png" and ".PNG".
    static func find(_ path: String, in root: URL) -> URL? {
        var url = root
        for part in path.split(separator: "/").map(String.init) {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
            guard let name = names.first(where: { $0.caseInsensitiveCompare(part) == .orderedSame }) else { return nil }
            url.appendPathComponent(name)
        }
        return url
    }

    private static func image(of piece: ArtPiece, at url: URL) -> CGImage? {
        CGImageSourceCreateWithURL(url as CFURL, nil)
            .flatMap { scaledImage($0, largestSide: piece.largestSide) }
            .flatMap { piece.patches.isEmpty ? $0 : ArtPatch.applying(piece.patches, to: $0) }
            .flatMap { piece.finish == .shading ? ArtShading.shading(of: $0) : $0 }
    }

    private static func scaledImage(_ source: CGImageSource, largestSide: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: largestSide
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func write(_ image: CGImage, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1,
                                                                nil) else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path])
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path])
        }
    }
}
