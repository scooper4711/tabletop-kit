#if canImport(SwiftUI)
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
private final class BundleMarker {}
#endif

/// A Society's emblem: Pathfinder's or Starfinder's, the same for every campaign of the game (R4).
public enum SocietyEmblem: String, CaseIterable, Sendable {
    case pathfinder
    case starfinder

    /// The About screen's credit for the emblems, for every app that shows one (R4.3).
    public static let credit = "The Pathfinder Society and Starfinder Society emblems are trademarks of Paizo Inc."

    /// The emblem of the campaign's game.
    public init(_ campaign: SocietyCampaign) {
        switch campaign {
        case .pathfinder1, .pathfinder2: self = .pathfinder
        case .starfinder1, .starfinder2: self = .starfinder
        }
    }

    /// The emblem, black on transparent, 80 points high: make it `.resizable()` and give it the text's height. It is a
    /// template, so it takes the foreground color. Nil when the app didn't ship the package's resource bundle: on the
    /// Mac its build must copy the `*.bundle` folders into `Contents/Resources`.
    public var image: Image? {
        Self.images[self] ?? nil
    }

    /// The resource's name, which `scripts/render-emblems.swift` writes.
    var resourceName: String {
        switch self {
        case .pathfinder: "organized-play-pf2e"
        case .starfinder: "organized-play-sf2e"
        }
    }

    private static let images: [SocietyEmblem: Image?] = Dictionary(
        uniqueKeysWithValues: allCases.map { ($0, $0.load()?.renderingMode(.template)) })

    /// The bundle picks the scale: `Image(_:bundle:)` won't do, since on the Mac it looks only in asset catalogs.
    private func load() -> Image? {
        guard let bundle = Self.bundle else { return nil }
        #if os(macOS)
        return bundle.image(forResource: resourceName).map { Image(nsImage: $0) }
        #else
        return UIImage(named: resourceName, in: bundle, with: nil).map { Image(uiImage: $0) }
        #endif
    }

    /// The package's resource bundle, or nil where the app didn't ship it. Not `Bundle.module`, which stops the app
    /// when the bundle is missing.
    static let bundle = findBundle(in: bundlePlaces)

    /// The bundle's names: as a dependency it takes the package's identity, as the root package (the kit's own tests)
    /// its name.
    static let bundleNames = ["tabletop-kit_OrganizedPlay", "TabletopKit_OrganizedPlay"]

    /// Where SwiftPM's own accessor looks (an app's resources, a framework's, a command-line tool's folder), and the
    /// folder of the bundle holding this code, where `swift test` puts it.
    static var bundlePlaces: [URL] {
        let code = Bundle(for: BundleMarker.self)
        return [Bundle.main.resourceURL, code.resourceURL, Bundle.main.bundleURL,
                code.bundleURL.deletingLastPathComponent()].compactMap { $0 }
    }

    /// The first of the bundle's names found in one of the places.
    static func findBundle(in places: [URL]) -> Bundle? {
        for place in places {
            for name in bundleNames {
                if let bundle = Bundle(url: place.appendingPathComponent(name + ".bundle")) { return bundle }
            }
        }
        return nil
    }
}

/// A class of this module, whose bundle `Bundle(for:)` finds.
private final class BundleMarker {}
#endif
