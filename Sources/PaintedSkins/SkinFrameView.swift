import SwiftUI

/// Draws a frame around a view. Decoration: nothing taps it and VoiceOver doesn't see it.
///
/// In a compact width only the top and bottom are drawn: the meaning stays, and the sides' width goes to the text.
struct SkinFrameView: View {
    let frame: SkinFrame
    @Environment(\.skin) private var skin
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        if isCompact {
            // Drawn wider than the view, so that the sides and corners fall outside, and cut there.
            drawing.padding(.horizontal, -sideOverhang).clipShape(OpenSides(reach: frame.reach + 4))
                .allowsHitTesting(false).accessibilityHidden(true)
        } else {
            drawing.allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    private var isCompact: Bool {
        #if os(iOS)
        sizeClass == .compact
        #else
        false
        #endif
    }

    private var sideOverhang: CGFloat { max(frame.cornerSize.width, 24) + frame.reach }

    private var drawing: some View {
        ZStack {
            edge
            corners
        }
        .padding(-frame.reach)
    }

    @ViewBuilder private var edge: some View {
        switch frame.edge {
        case .ring(let layer), .line(let layer):
            SkinFaceView([layer])
        case let .rails(name, isUpright, thickness):
            SkinRails(piece: skin.art.piece(name), isUpright: isUpright, thickness: thickness)
        }
    }

    @ViewBuilder private var corners: some View {
        switch frame.corners {
        case .none:
            EmptyView()
        case .studs(let name):
            let half = CGSize(width: frame.cornerSize.width / 2, height: frame.cornerSize.height / 2)
            ForEach(SkinCorner.allCases, id: \.self) { corner in
                corner.placed(image(name)
                    .offset(x: corner.isLeading ? -half.width + 5 : half.width - 5,
                            y: corner.isTop ? -half.height + 5 : half.height - 5))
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

    private func rail(_ piece: CGImage, along length: CGFloat, turned degrees: Double) -> some View {
        Image(decorative: piece, scale: 1).resizable().interpolation(.high)
            .frame(width: isUpright ? thickness : length, height: isUpright ? length : thickness)
            .rotationEffect(.degrees(degrees))
    }
}

/// A view's own width, and this much more above and below.
private struct OpenSides: Shape {
    let reach: CGFloat

    func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: 0, dy: -reach))
    }
}
