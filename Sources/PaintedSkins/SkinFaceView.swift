import ArtPieces
import SwiftUI

/// Draws layers of a face at any size. Decoration: nothing taps it and VoiceOver doesn't see it.
public struct SkinFaceView: View {
    private let layers: [SkinLayer]
    private let tint: SkinTint
    @Environment(\.skin) private var skin

    public init(_ layers: [SkinLayer], tint: SkinTint = .standard) {
        self.layers = layers
        self.tint = tint
    }

    public var body: some View {
        GeometryReader { geometry in
            ForEach(Array(layers.enumerated()), id: \.offset) { _, layer in
                placed(layer, in: geometry.size)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func placed(_ layer: SkinLayer, in view: CGSize) -> some View {
        let reach = layer.reach
        let size = CGSize(width: view.width + 2 * reach.sides * view.height,
                          height: view.height * (1 + reach.top + reach.bottom))
        return drawing(layer, size: size)
            .frame(width: size.width, height: size.height)
            .offset(x: -reach.sides * view.height, y: -reach.top * view.height)
    }

    @ViewBuilder
    private func drawing(_ layer: SkinLayer, size: CGSize) -> some View {
        switch layer.paint {
        case .color(let color, let opacity):
            color.color.opacity(opacity)
        case .line(let color, let thickness):
            color.color.frame(height: thickness).frame(maxHeight: .infinity, alignment: .bottom)
        case .piece(let name):
            image(skin.art.piece(name), layer: layer, size: size)
        case .shaded(let name, let color):
            image(skin.art.piece(name, tinted: color), layer: layer, size: size)
        case .tinted(let name, let standard):
            image(skin.art.piece(name, tinted: color(standard)), layer: layer, size: size)
        }
    }

    @ViewBuilder
    private func image(_ piece: CGImage?, layer: SkinLayer, size: CGSize) -> some View {
        if let piece {
            if layer.middle == .covering {
                Image(decorative: piece, scale: 1).resizable().interpolation(.high).scaledToFill()
                    .frame(width: size.width, height: size.height).clipped()
            } else {
                sliced(piece, layer: layer, size: size)
            }
        }
    }

    private func sliced(_ piece: CGImage, layer: SkinLayer, size: CGSize) -> some View {
        let slice = SkinSlice(piece: CGSize(width: piece.width, height: piece.height), view: size, layer: layer)
        let caps = EdgeInsets(top: slice.caps.height, leading: slice.caps.width,
                              bottom: slice.caps.height, trailing: slice.caps.width)
        return Image(decorative: piece, scale: slice.scale)
            .resizable(capInsets: caps, resizingMode: layer.middle == .tiled ? .tile : .stretch)
            .interpolation(.high)
    }

    private func color(_ standard: HexColor) -> HexColor {
        guard case .color(let color) = tint else { return standard }
        return color
    }
}
