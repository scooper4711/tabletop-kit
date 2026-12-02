import ArtPieces
import Foundation
import PaintedSkins

/// `SkinArtImport [--with edges,forms,levels,standings] PACKS_FOLDER OUTPUT_FOLDER [EXTRA_PIECES.json]`
///
/// Copies the painted skins' art, and the app's extra pieces if it has a list, from the user's Rexard packs (as Humble
/// Bundle's downloads unpack) into an app's folder, such as `Generated/SkinArt`. Missing pieces are listed; a skin
/// that lacks one isn't used. Only the groups after `--with` are copied, so a group the app doesn't use is never
/// missing.
func stop(_ message: String, code: Int32) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

var words = Array(CommandLine.arguments.dropFirst())
var groups: Set<SkinGroup> = []
if words.first == "--with" {
    let names = words.dropFirst().first?.split(separator: ",").map(String.init) ?? []
    words.removeFirst(min(2, words.count))
    groups = Set(names.compactMap(SkinGroup.init))
    let known = SkinGroup.allCases.map(\.rawValue).joined(separator: ", ")
    if names.isEmpty || groups.count < Set(names).count { stop("--with takes some of: \(known)", code: 2) }
}
let arguments = words.map { URL(fileURLWithPath: $0) }
guard (2...3).contains(arguments.count) else {
    stop("Usage: SkinArtImport [--with GROUPS] PACKS_FOLDER OUTPUT_FOLDER [EXTRA_PIECES.json]", code: 2)
}
do {
    let pieces = try SkinArtManifest.pieces(groups: groups, adding: arguments.dropFirst(2).flatMap(ArtPiece.list))
    let missing = try ArtPieceCopier.copy(pieces, from: arguments[0], to: arguments[1])
    print("Copied \(pieces.count - missing.count) of \(pieces.count) pieces of skin art.")
    for piece in missing { print("  Missing \(piece.packPath) (\(piece.name))") }
} catch {
    stop("Copying the skin art failed: \(error)", code: 1)
}
