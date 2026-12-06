#if canImport(SwiftUI)
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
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
    /// template, so it takes the foreground color; nil only if the package lost its resource.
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
        #if os(macOS)
        Bundle.module.image(forResource: resourceName).map { Image(nsImage: $0) }
        #else
        UIImage(named: resourceName, in: .module, with: nil).map { Image(uiImage: $0) }
        #endif
    }
}
#endif
