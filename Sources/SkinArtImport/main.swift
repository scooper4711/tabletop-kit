import ArtPieces
import Foundation
import PaintedSkins

/// `SkinArtImport PACKS_FOLDER OUTPUT_FOLDER [EXTRA_PIECES.json]`
///
/// Copies the painted skins' art, and the app's extra pieces if it has a list, from the user's Rexard packs (as Humble
/// Bundle's downloads unpack) into an app's folder, such as `Generated/SkinArt`. Missing pieces are listed; a skin
/// that lacks one isn't used.
let arguments = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath: $0) }
guard (2...3).contains(arguments.count) else {
    FileHandle.standardError.write(Data("Usage: SkinArtImport PACKS_FOLDER OUTPUT_FOLDER [EXTRA_PIECES.json]\n".utf8))
    exit(2)
}
do {
    let pieces = try SkinArtManifest.pieces(adding: arguments.dropFirst(2).flatMap(ArtPiece.list))
    let missing = try ArtPieceCopier.copy(pieces, from: arguments[0], to: arguments[1])
    print("Copied \(pieces.count - missing.count) of \(pieces.count) pieces of skin art.")
    for piece in missing { print("  Missing \(piece.packPath) (\(piece.name))") }
} catch {
    FileHandle.standardError.write(Data("Copying the skin art failed: \(error)\n".utf8))
    exit(1)
}
