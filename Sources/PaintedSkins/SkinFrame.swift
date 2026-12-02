import ArtPieces
import CoreGraphics

/// What is drawn along a face's edges. Its corners keep their size whatever the view's, and it takes no space.
public struct SkinFrame: Sendable, Equatable {
    /// How the edges are made.
    public enum Edge: Sendable, Equatable {
        /// Nothing between the corners.
        case none
        /// One piece around everything.
        case ring(SkinLayer)
        /// A rail along each edge, from a piece drawn upright or lying, repeated at this thickness.
        case rails(String, isUpright: Bool, thickness: CGFloat)
        /// A line around everything.
        case outline(HexColor, thickness: CGFloat)

        var piece: String? {
            switch self {
            case .none, .outline: return nil
            case .ring(let layer): return layer.piece
            case .rails(let name, _, _): return name
            }
        }

        var thickness: CGFloat {
            switch self {
            case .none, .ring: return 0
            case .rails(_, _, let thickness), .outline(_, let thickness): return thickness
            }
        }
    }

    /// What is on the corners.
    public enum Corners: Sendable, Equatable {
        case none
        /// The same piece on each, centered where the rails cross.
        case studs(String)
        /// The same piece on each, inside the rails: for a screen without room around the edge.
        case studsInside(String)
        /// The top right corner's piece, mirrored for the others.
        case mirrored(String)
        /// Top left, top right, bottom left, bottom right.
        case each([String])

        var pieces: [String] {
            switch self {
            case .none: return []
            case .studs(let name), .studsInside(let name), .mirrored(let name): return [name]
            case .each(let names): return names
            }
        }
    }

    /// A panel narrower than this has the thin outline.
    public static let narrowWidth: CGFloat = 480

    public var edge: Edge
    /// The whole, thin outline of a narrow panel, without corners.
    public var narrowEdge: Edge
    public var corners = Corners.none
    public var cornerSize = CGSize.zero
    /// How far the frame reaches past a wide view. A narrow one's doesn't.
    public var reach: CGFloat = 0
    /// The room an app leaves inside it.
    public var inset: CGFloat = 20
    public var narrowInset: CGFloat = 14

    public init(edge: Edge, narrowEdge: Edge) {
        self.edge = edge
        self.narrowEdge = narrowEdge
    }

    /// The frame with something on its corners.
    public func with(_ corners: Corners, size: CGSize) -> SkinFrame {
        var frame = self
        frame.corners = corners
        frame.cornerSize = size
        return frame
    }

    /// The frame reaching this far past its view.
    public func reaching(_ reach: CGFloat) -> SkinFrame {
        var frame = self
        frame.reach = reach
        return frame
    }

    /// The names of the pieces it draws, in either form.
    var pieces: [String] { [edge, narrowEdge].compactMap(\.piece) + corners.pieces }

    /// The frame as a view of this width shows it.
    func form(forWidth width: CGFloat) -> SkinFrame {
        guard width < Self.narrowWidth else { return self }
        var form = SkinFrame(edge: narrowEdge, narrowEdge: narrowEdge)
        form.inset = narrowInset
        return form
    }

    /// Where a stud's corner is, from the frame's corner.
    var studOffset: CGSize {
        guard case .studs = corners else { return .zero }
        return CGSize(width: (edge.thickness - cornerSize.width) / 2, height: (edge.thickness - cornerSize.height) / 2)
    }
}
