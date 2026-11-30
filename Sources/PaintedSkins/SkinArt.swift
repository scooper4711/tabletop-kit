import ArtPieces
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI

/// The pieces in an app's folder, as `<name>.png`. An app makes one and keeps it: each piece is decoded once, and each
/// tinted copy made once. Any number of skins can draw from it.
@MainActor
public final class SkinArt {
    private struct TintedName: Hashable {
        let name: String
        let color: HexColor
    }

    private let folder: URL?
    private var found: [String: Bool] = [:]
    private var pieces: [String: CGImage?] = [:]
    private var tinted: [TintedName: CGImage?] = [:]

    /// Art without any pieces.
    public nonisolated static let none = SkinArt()

    /// The art in a folder, which may lack pieces or not exist.
    public nonisolated init(folder: URL) {
        self.folder = folder
    }

    private nonisolated init() {
        folder = nil
    }

    /// Whether a piece is there. It reads the file's header only, once.
    public func hasPiece(_ name: String) -> Bool {
        if let known = found[name] { return known }
        let isThere = source(name).map { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) != nil } ?? false
        found[name] = isThere
        return isThere
    }

    /// A piece as an image; nil when it is missing. An icon is drawn as a template, in its text's color:
    /// `image("trophy")?.renderingMode(.template)`.
    public func image(_ name: String, scale: CGFloat = 1) -> Image? {
        piece(name).map { Image(decorative: $0, scale: scale) }
    }

    func piece(_ name: String) -> CGImage? {
        if let known = pieces[name] { return known }
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        let image = source(name).flatMap { CGImageSourceCreateImageAtIndex($0, 0, options) }
        pieces[name] = .some(image)
        return image
    }

    func piece(_ name: String, tinted color: HexColor) -> CGImage? {
        let key = TintedName(name: name, color: color)
        if let known = tinted[key] { return known }
        let image = piece(name).flatMap { ArtShading.tinted($0, with: color) }
        tinted[key] = .some(image)
        return image
    }

    private func source(_ name: String) -> CGImageSource? {
        folder.flatMap { CGImageSourceCreateWithURL($0.appendingPathComponent(name + ".png") as CFURL, nil) }
    }
}
