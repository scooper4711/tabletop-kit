#if canImport(SwiftUI)
import Bestiary
import SwiftUI
import TablesideShared
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The icon that stands in for a creature without art: a drawing for each family (turnkeeper#153).
public enum CreatureIcon {
    /// The About screen's credit for the drawings, for every app that shows one; their license asks for it.
    public static let credit = """
        The creature icons are from game-icons.net, by Caro Asercion, Cathelineau, Delapouite, Lorc and \
        Skoll, used under CC BY 3.0 (creativecommons.org/licenses/by/3.0). Changed: background removed, recolored.
        """

    /// The family's drawing, or the beast's paw for a creature without a family. It is square, 64 points, and a
    /// template: make it `.resizable()` and it takes the foreground color.
    ///
    /// Nil when the app didn't ship the package's resource bundle: on the Mac its build must copy the `*.bundle`
    /// folders into `Contents/Resources`. A missing drawing stops a debug build.
    public static func image(for family: CreatureFamily?) -> Image? {
        let family = family ?? .beast
        assert(images[family] != nil, "The \(family.rawValue) icon is missing: did the app ship the resource bundle?")
        return drawing(for: family, in: images)
    }

    /// The family's own drawing, or else its broader family's, or else the paw.
    static func drawing<Drawing>(for family: CreatureFamily, in drawings: [CreatureFamily: Drawing]) -> Drawing? {
        drawings[family] ?? family.broader.flatMap { drawings[$0] } ?? drawings[.beast]
    }

    static let bundle = PackageBundle.find("CreatureIcons", besideCodeOf: BundleMarker.self)

    /// The resource's name, which `Artwork/CreatureIcons/render.swift` writes.
    static func resourceName(_ family: CreatureFamily) -> String { "creature-\(family.rawValue)" }

    private static let images: [CreatureFamily: Image] = Dictionary(
        uniqueKeysWithValues: CreatureFamily.allCases.compactMap { family in
            load(family).map { (family, $0.renderingMode(.template)) }
        })

    /// The bundle picks the scale: `Image(_:bundle:)` won't do, since on the Mac it looks only in asset catalogs.
    private static func load(_ family: CreatureFamily) -> Image? {
        guard let bundle else { return nil }
        #if os(macOS)
        return bundle.image(forResource: resourceName(family)).map { Image(nsImage: $0) }
        #else
        return UIImage(named: resourceName(family), in: bundle, with: nil).map { Image(uiImage: $0) }
        #endif
    }
}

/// A class of this module, so `PackageBundle` can look beside its code.
private final class BundleMarker {}
#endif
