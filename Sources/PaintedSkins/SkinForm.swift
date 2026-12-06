import SwiftUI

/// Where a row sits in a form's section, which decides the part of the section's face it paints on iOS.
public enum SkinFormRowPosition: Sendable, Equatable {
    /// The section's only row: the whole face.
    case only
    /// The top row: the face's top and sides.
    case first
    /// A row between two others: only the face's sides.
    case middle
    /// The bottom row: the face's sides and bottom.
    case last

    /// The position of a section's row by its index among `count` rows.
    public init(index: Int, count: Int) {
        switch (index == 0, index == count - 1) {
        case (true, true): self = .only
        case (true, false): self = .first
        case (false, true): self = .last
        case (false, false): self = .middle
        }
    }

    /// How far the face reaches past the row's top and bottom, out of sight: so far that a corner or an edge of the
    /// face drawn there is cut off.
    func reach(_ hidden: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        switch self {
        case .only: (0, 0)
        case .first: (0, hidden)
        case .middle: (hidden, hidden)
        case .last: (hidden, 0)
        }
    }
}

extension View {
    /// Paints a grouped `Form`: each section has the edge's face, over the skin's background. In Flat the form is left
    /// as it is.
    ///
    /// On the Mac a form draws each section as a `GroupBox`, which this restyles, so the rows need nothing more. A
    /// `GroupBox` inside the form gets the section's style too. On iOS a form section has no view of its own: each row
    /// paints its part of the face with `skinFormRow(_:)`.
    public func skinForm(_ edge: SkinEdge) -> some View {
        modifier(SkinForm(edge: edge))
    }

    /// Paints a row's part of its section's face on iOS, where the section has no view of its own (see `skinForm`).
    /// On the Mac and in Flat it does nothing.
    public func skinFormRow(_ position: SkinFormRowPosition, edge: SkinEdge) -> some View {
        modifier(SkinFormRow(position: position, edge: edge))
    }
}

private struct SkinForm: ViewModifier {
    let edge: SkinEdge
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if skin.face(edge.slot) == nil {
            content
        } else {
            content
                // Headers and footers lie on the background: its ink. Each section's face gives its rows their own.
                .skinInk(on: .background)
                #if os(macOS)
                .groupBoxStyle(SkinSectionBoxStyle(edge: edge))
                #endif
                .scrollContentBackground(.hidden)
                .background { SkinBackground { Color.clear }.ignoresSafeArea() }
        }
    }
}

#if os(macOS)
/// A Mac form's section in its edge's face, with the room the edge needs.
private struct SkinSectionBoxStyle: GroupBoxStyle {
    let edge: SkinEdge

    func makeBody(configuration: Configuration) -> some View {
        SkinSectionBox(edge: edge, content: configuration.content)
    }
}

private struct SkinSectionBox<Content: View>: View {
    let edge: SkinEdge
    let content: Content
    @Environment(\.skin) private var skin

    var body: some View {
        if let face = skin.face(edge.slot) {
            content
                .padding(.vertical, 4)
                .padding(.horizontal, max(0, face.edgeInset(forWidth: SkinFrame.narrowWidth) - 10))
                .modifier(SkinPaint(face: face, tint: .standard))
                .padding(.vertical, face.overhang)
        } else {
            content
        }
    }
}
#endif

extension SkinFace {
    /// How far a frame stands out past the face, so that two sections' frames don't touch: its reach, and half a
    /// stud, which is centered where the rails cross. Other corners lie inside.
    var overhang: CGFloat {
        guard let frame else { return 0 }
        guard case .studs = frame.corners else { return frame.reach }
        return frame.cornerSize.height / 2 + frame.reach
    }
}

private struct SkinFormRow: ViewModifier {
    let position: SkinFormRowPosition
    let edge: SkinEdge
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        #if os(iOS)
        if let face = skin.face(edge.slot) {
            content
                .modifier(SkinInked(face: face))
                .listRowBackground(SkinFaceSlice(face: face, position: position).environment(\.skin, skin))
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// The part of a face that a row of its section shows: the whole face drawn taller than the row, and cut to it.
struct SkinFaceSlice: View {
    /// Past a frame's corners, whatever its size.
    static let hidden: CGFloat = 400

    let face: SkinFace
    let position: SkinFormRowPosition

    var body: some View {
        let reach = position.reach(Self.hidden)
        GeometryReader { geometry in
            Color.clear
                .modifier(SkinPaint(face: face, tint: .standard))
                .frame(width: geometry.size.width, height: geometry.size.height + reach.top + reach.bottom)
                .offset(y: -reach.top)
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
