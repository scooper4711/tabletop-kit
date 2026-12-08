import ArtPieces
import SwiftUI

/// The colors of text on a face.
public struct SkinInk: Sendable, Equatable {
    public var primary: HexColor
    public var secondary: HexColor
    /// Links and other text to tap.
    public var accent: HexColor

    public init(primary: HexColor, secondary: HexColor, accent: HexColor) {
        self.primary = primary
        self.secondary = secondary
        self.accent = accent
    }

    /// The same color for all text.
    public static func only(_ color: HexColor) -> SkinInk {
        SkinInk(primary: color, secondary: color, accent: color)
    }

    /// White and black: one of the two is readable on any color.
    static let plain = [SkinInk.only(0xFFFFFF), .only(0x000000)]

    var all: [HexColor] { SkinInkRole.allCases.map { self[$0] } }
}

/// Which of a face's inks a text takes. A face gives the primary one to everything in it.
public enum SkinInkRole: CaseIterable, Sendable {
    case primary
    case secondary
    /// Links and other text to tap.
    case accent
}

extension SkinInk {
    /// The ink for a role.
    public subscript(role: SkinInkRole) -> HexColor {
        switch role {
        case .primary: return primary
        case .secondary: return secondary
        case .accent: return accent
        }
    }
}

/// The shape a face cuts its content to.
public enum SkinShape: String, Sendable, CaseIterable, Codable {
    case rectangle
    case circle
    /// Points at the top and bottom.
    case hexagon
    /// Points at the sides, as far out as a third of its height or a little less.
    case plate
    /// Narrower at the bottom.
    case banner
}

/// How a slot is painted in one skin.
public struct SkinFace: Sendable, Equatable {
    /// Drawn behind the content, the first at the back.
    public var layers: [SkinLayer]
    /// Drawn over the content: a portrait's frame.
    public var front: [SkinLayer] = []
    /// The color text sits on: the mean color of what the layers paint, before any tint.
    public var ground: HexColor
    public var ink: SkinInk
    /// Drawn along the edges, over the layers and under nothing: an edge takes no space.
    public var frame: SkinFrame?
    /// The inks for tints that `ink` doesn't read on.
    public var otherInks: [SkinInk] = []
    public var shape = SkinShape.rectangle
    /// How far above its middle a level's or a standing's words are.
    public var contentOffset: CGFloat = 0
    /// Where a standing's symbol and words go, in its 118 by 142 points, stacked from the top: the plain cloth of a
    /// banner, inside its border and above its point. Nil centers them on the whole face, 17 points in from its sides.
    public var wordsArea: CGRect?
    /// Whether text gets a thin dark shadow.
    public var isTextShadowed = false
    /// Whether what it paints runs on under the status bar or the home indicator when it lies at the screen's edge, as
    /// a system bar's background does. Its content stays where it is.
    public var runsUnderSafeArea = false

    public init(_ layers: [SkinLayer], ground: HexColor, ink: SkinInk) {
        self.layers = layers
        self.ground = ground
        self.ink = ink
    }

    /// The names of the pieces it draws.
    public var pieces: [String] { (layers + front).compactMap(\.piece) + (frame?.pieces ?? []) }

    /// The color text sits on when a view asks for a tint. Shading is centered on the color, so the color stands for
    /// the painted face.
    public func ground(_ tint: SkinTint) -> HexColor {
        guard case .color(let color) = tint, let layer = tintedLayer else { return ground }
        return color.scaled(by: layer.shade)
    }

    /// The ink for a tint: the first that is readable on it, the face's own before the others, else the one that reads
    /// best.
    public func ink(_ tint: SkinTint) -> SkinInk {
        let inks = [ink] + otherInks
        return inks.first { contrast(of: $0, tint) >= Contrast.readable }
            ?? inks.max { contrast(of: $0, tint) < contrast(of: $1, tint) } ?? ink
    }

    /// The face as a tint makes it: its ground, and the ink for it.
    func tinted(_ tint: SkinTint) -> SkinFace {
        var face = self
        face.ground = ground(tint)
        face.ink = ink(tint)
        return face
    }

    /// The least contrast any of its inks has on it. Text needs `Contrast.readable`.
    public func leastContrast(_ tint: SkinTint = .standard) -> Double {
        contrast(of: ink(tint), tint)
    }

    /// The color scheme its ink needs: dark for light ink, so the system's own colors read on it too.
    public var colorScheme: ColorScheme {
        Contrast.luminance(ink.primary) > Contrast.luminance(ground) ? .dark : .light
    }

    private func contrast(of ink: SkinInk, _ tint: SkinTint) -> Double {
        ink.all.map { Contrast.ratio($0, ground(tint)) }.min() ?? 1
    }

    private var tintedLayer: SkinLayer? {
        layers.first { layer in
            if case .tinted = layer.paint { return true }
            return false
        }
    }
}

/// The color a view asks a tintable face for.
public enum SkinTint: Sendable, Hashable {
    /// The face's own.
    case standard
    case color(HexColor)
}
