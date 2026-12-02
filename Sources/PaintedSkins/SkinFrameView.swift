import SwiftUI

/// Draws a frame around a view, in the form its width asks for. Decoration: nothing taps it and VoiceOver doesn't see
/// it.
struct SkinFrameView: View {
    let frame: SkinFrame

    var body: some View {
        GeometryReader { geometry in
            let form = frame.form(forWidth: geometry.size.width)
            SkinFrameDrawing(frame: form).padding(-form.reach)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One form of a frame.
private struct SkinFrameDrawing: View {
    let frame: SkinFrame
    @Environment(\.skin) private var skin

    var body: some View {
        ZStack {
            edge
            corners
        }
    }

    @ViewBuilder private var edge: some View {
        switch frame.edge {
        case .none:
            Color.clear
        case .ring(let layer):
            SkinFaceView([layer])
        case let .rails(name, isUpright, thickness):
            SkinRails(piece: skin.art.piece(name), isUpright: isUpright, thickness: thickness)
        case let .outline(color, thickness):
            Rectangle().strokeBorder(color.color, lineWidth: thickness)
        }
    }

    @ViewBuilder private var corners: some View {
        switch frame.corners {
        case .none:
            EmptyView()
        case .studs(let name), .studsInside(let name):
            let offset = frame.studOffset
            ForEach(SkinCorner.allCases, id: \.self) { corner in
                corner.placed(image(name).offset(x: corner.isLeading ? offset.width : -offset.width,
                                                 y: corner.isTop ? offset.height : -offset.height))
            }
        case .mirrored(let name):
            ForEach(SkinCorner.allCases, id: \.self) { corner in
                corner.placed(image(name).scaleEffect(x: corner.isLeading ? -1 : 1, y: corner.isTop ? 1 : -1))
            }
        case .each(let names):
            ForEach(Array(zip(SkinCorner.allCases, names)), id: \.0) { corner, name in
                corner.placed(image(name))
            }
        }
    }

    @ViewBuilder
    private func image(_ name: String) -> some View {
        if let piece = skin.art.piece(name) {
            Image(decorative: piece, scale: 1).resizable().interpolation(.high)
                .frame(width: frame.cornerSize.width, height: frame.cornerSize.height)
        }
    }
}

/// The corners of a frame, in the order `SkinFrame.Corners.each` names their pieces.
enum SkinCorner: CaseIterable {
    case topLeading
    case topTrailing
    case bottomLeading
    case bottomTrailing

    var isTop: Bool { self == .topLeading || self == .topTrailing }
    var isLeading: Bool { self == .topLeading || self == .bottomLeading }

    var alignment: Alignment {
        Alignment(horizontal: isLeading ? .leading : .trailing, vertical: isTop ? .top : .bottom)
    }

    @MainActor
    func placed(_ view: some View) -> some View {
        view.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }
}

/// A rail along each edge, made from one piece turned for the others.
private struct SkinRails: View {
    let piece: CGImage?
    let isUpright: Bool
    let thickness: CGFloat

    var body: some View {
        if let piece {
            GeometryReader { geometry in
                let size = geometry.size
                rail(piece, along: size.width, turned: isUpright ? -90 : 0)
                    .position(x: size.width / 2, y: thickness / 2)
                rail(piece, along: size.width, turned: isUpright ? 90 : 180)
                    .position(x: size.width / 2, y: size.height - thickness / 2)
                rail(piece, along: size.height, turned: isUpright ? 0 : -90)
                    .position(x: thickness / 2, y: size.height / 2)
                rail(piece, along: size.height, turned: isUpright ? 180 : 90)
                    .position(x: size.width - thickness / 2, y: size.height / 2)
            }
        }
    }

    /// The piece repeated along a length, at the scale that gives its thickness.
    private func rail(_ piece: CGImage, along length: CGFloat, turned degrees: Double) -> some View {
        let pixels = CGFloat(isUpright ? piece.width : piece.height)
        return Image(decorative: piece, scale: pixels / thickness).resizable(resizingMode: .tile)
            .interpolation(.high)
            .frame(width: isUpright ? thickness : length, height: isUpright ? length : thickness)
            .rotationEffect(.degrees(degrees))
    }
}
