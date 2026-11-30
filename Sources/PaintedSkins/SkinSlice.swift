import CoreGraphics

/// How a piece fits a view: how many of its pixels go to a point, and how much of each edge keeps its proportions.
struct SkinSlice: Equatable {
    /// The image's scale: pixels per point.
    let scale: CGFloat
    /// The caps at the sides and at the top and bottom, in points.
    let caps: CGSize

    /// - Parameters:
    ///   - piece: The piece's size in pixels.
    ///   - view: The view's size in points.
    init(piece: CGSize, view: CGSize, layer: SkinLayer) {
        let shortSide = min(piece.width, piece.height)
        let capPixels = CGSize(width: shortSide * layer.caps.horizontal, height: shortSide * layer.caps.vertical)
        // Points per pixel: as tall as the view or the layer allows, and no larger than its corners fit.
        let points = max(min(min(view.height, layer.tallest) / max(piece.height, 1),
                             Self.fit(capPixels.width, in: view.width),
                             Self.fit(capPixels.height, in: view.height)), 0.001)
        scale = 1 / points
        caps = CGSize(width: capPixels.width * points, height: capPixels.height * points)
    }

    /// The scale at which two caps leave a little of a length between them.
    private static func fit(_ cap: CGFloat, in length: CGFloat) -> CGFloat {
        cap > 0 ? length * 0.49 / cap : .infinity
    }
}
