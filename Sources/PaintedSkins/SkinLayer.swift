import ArtPieces
import CoreGraphics

/// One thing a face draws: a piece, a color or a line.
public struct SkinLayer: Sendable, Equatable {
    /// What is drawn.
    public enum Paint: Sendable, Equatable {
        /// A piece as the pack painted it.
        case piece(String)
        /// A shading piece, always in the same color.
        case shaded(String, HexColor)
        /// A shading piece in the color the view asks for, or in this one when it asks for none.
        case tinted(String, standard: HexColor)
        case color(HexColor, opacity: Double)
        /// A line this many points thick along the bottom.
        case line(HexColor, thickness: CGFloat)
    }

    /// How a piece fills what its corners leave.
    public enum Middle: Sendable {
        case stretched
        /// Repeated at its own proportions: for a panel of any height.
        case tiled
        /// No corners kept: the whole piece, scaled to cover the view, with what sticks out cut off.
        case covering
    }

    /// The parts of a piece's edges that keep their proportions, as fractions of its short side.
    public struct Caps: Sendable, Equatable {
        public var horizontal: CGFloat
        public var vertical: CGFloat

        public init(horizontal: CGFloat, vertical: CGFloat) {
            self.horizontal = horizontal
            self.vertical = vertical
        }

        public static let none = Caps(horizontal: 0, vertical: 0)

        public static func all(_ fraction: CGFloat) -> Caps {
            Caps(horizontal: fraction, vertical: fraction)
        }
    }

    /// How far a layer reaches past its view, as fractions of the view's height. It takes no space.
    public struct Reach: Sendable, Equatable {
        public var top: CGFloat
        public var bottom: CGFloat
        public var sides: CGFloat

        public init(top: CGFloat, bottom: CGFloat, sides: CGFloat) {
            self.top = top
            self.bottom = bottom
            self.sides = sides
        }

        public static let none = Reach(top: 0, bottom: 0, sides: 0)

        public static func all(_ fraction: CGFloat) -> Reach {
            Reach(top: fraction, bottom: fraction, sides: fraction)
        }
    }

    public var paint: Paint
    public var caps = Caps.none
    /// The piece's maximum scale, written as the most points tall its whole height is drawn. In a taller view its
    /// corners stop growing and its middle takes the rest.
    public var tallest = CGFloat.infinity
    public var middle = Middle.stretched
    public var reach = Reach.none

    public init(_ paint: Paint, caps: Caps = .none, tallest: CGFloat = .infinity, middle: Middle = .stretched) {
        self.paint = paint
        self.caps = caps
        self.tallest = tallest
        self.middle = middle
    }

    /// The layer reaching past its view.
    public func reaching(_ reach: Reach) -> SkinLayer {
        var layer = self
        layer.reach = reach
        return layer
    }

    /// The name of the piece it draws, if it draws one.
    public var piece: String? {
        switch paint {
        case .piece(let name), .shaded(let name, _), .tinted(let name, _): return name
        case .color, .line: return nil
        }
    }

    /// The name of the piece, when it is drawn by its shading and so has to be imported that way.
    public var shadingPiece: String? {
        switch paint {
        case .shaded(let name, _), .tinted(let name, _): return name
        case .piece, .color, .line: return nil
        }
    }
}
