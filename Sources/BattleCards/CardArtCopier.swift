import ArtPieces
import Foundation

/// Copies the cards' UI art from the user's Rexard packs into an app's folder (`CardArtPieces.manifest`), so it
/// ships inside the app and nowhere else.
public enum CardArtCopier {
    /// Pieces larger than this on their long side are scaled down: the cards never draw them larger.
    public static let largestSide = ArtPiece.standardLargestSide

    /// Copies every piece found under `packs` into `folder` as `<name>.png`; returns the pieces it couldn't find.
    @discardableResult
    public static func copy(from packs: URL, to folder: URL) throws -> [ArtPiece] {
        try ArtPieceCopier.copy(CardArtPieces.manifest, from: packs, to: folder)
    }
}
