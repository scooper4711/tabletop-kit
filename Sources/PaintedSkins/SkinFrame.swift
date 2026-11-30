import CoreGraphics

/// What is drawn along a face's edges. Its corners keep their size whatever the view's, and it takes no space.
public struct SkinFrame: Sendable, Equatable {
    /// How the edges are made.
    public enum Edge: Sendable, Equatable {
        /// One piece around everything.
        case ring(SkinLayer)
        /// A rail along each edge, from a piece drawn upright or lying, with its thickness.
        case rails(String, isUpright: Bool, thickness: CGFloat)
        /// No edge between the corners but a line.
        case line(SkinLayer)
    }

    /// What is on the corners.
    public enum Corners: Sendable, Equatable {
        case none
        /// The same piece on each, centered on the corner.
        case studs(String)
        /// The top right corner's piece, mirrored for the others.
        case mirrored(String)
        /// Top left, top right, bottom left, bottom right.
        case each([String])
    }

    public var edge: Edge
    public var corners: Corners
    public var cornerSize: CGSize
    /// How far the frame reaches past the view.
    public var reach: CGFloat

    public init(edge: Edge, corners: Corners = .none, cornerSize: CGSize = .zero, reach: CGFloat = 0) {
        self.edge = edge
        self.corners = corners
        self.cornerSize = cornerSize
        self.reach = reach
    }

    /// The names of the pieces it draws.
    var pieces: [String] { edgePieces + cornerPieces }

    private var edgePieces: [String] {
        switch edge {
        case .ring(let layer), .line(let layer): return [layer.piece].compactMap { $0 }
        case .rails(let name, _, _): return [name]
        }
    }

    private var cornerPieces: [String] {
        switch corners {
        case .none: return []
        case .studs(let name), .mirrored(let name): return [name]
        case .each(let names): return names
        }
    }
}
