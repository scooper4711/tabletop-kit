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
public enum SkinShape: Sendable {
    case rectangle
    case circle
    /// Points at the top and bottom.
    case hexagon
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
    public var shape = SkinShape.rectangle
    /// How far above its middle a level's or a standing's words are.
    public var contentOffset: CGFloat = 0
    /// Whether text gets a thin dark shadow.
    public var isTextShadowed = false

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
        guard case .color(let color) = tint, isTintable else { return ground }
        return color
    }

    /// The least contrast any of its inks has on it. Text needs `Contrast.readable`.
    public func leastContrast(_ tint: SkinTint = .standard) -> Double {
        ink.all.map { Contrast.ratio($0, ground(tint)) }.min() ?? 1
    }

    /// The color scheme its ink needs: dark for light ink, so the system's own colors read on it too.
    public var colorScheme: ColorScheme {
        Contrast.luminance(ink.primary) > Contrast.luminance(ground) ? .dark : .light
    }

    private var isTintable: Bool {
        layers.contains { layer in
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
