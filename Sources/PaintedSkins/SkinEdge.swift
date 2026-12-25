import SwiftUI

/// What an edge says about what it holds. Frames don't nest: inside a subject or a section there are only notes, rows
/// and controls. A column that fills the window's height has no edge, only a ground.
public enum SkinEdge: CaseIterable, Sendable {
    /// The one thing a pane shows, whatever kind it is. At most one in a pane.
    case subject
    /// A part of a screen that holds many things.
    case section
    /// Words, or a part of a larger thing.
    case note

    var slot: SkinSlot {
        switch self {
        case .subject: return .subject
        case .section: return .section
        case .note: return .panel
        }
    }
}

extension View {
    /// A panel with the edge that says what it holds.
    public func skinEdge<Flat: View>(_ edge: SkinEdge, @ViewBuilder flat: (Self) -> Flat) -> some View {
        skinFace(edge.slot, flat: flat)
    }

    /// Room inside an edge, for the form its panel's width gives it. The view fills the width it is offered. In Flat
    /// it is left as it is.
    public func skinEdgePadding(_ edge: SkinEdge) -> some View {
        modifier(SkinEdgePadding(edge: edge))
    }
}

private struct SkinEdgePadding: ViewModifier {
    let edge: SkinEdge
    @Environment(\.skin) private var skin
    @State private var width = CGFloat.infinity

    func body(content: Content) -> some View {
        if let face = skin.face(edge.slot) {
            content
                .padding(face.edgeInset(forWidth: width))
                // To the top: a child laid out at another height than it reported, as a `LazyVStack` whose estimate was
                // off, would else be centered, its title in the frame's upper edge (tabletop-kit#137).
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        } else {
            content
        }
    }
}

extension SkinFace {
    /// The room inside its edge at a width. A face without a frame keeps the room a narrow frame needs.
    func edgeInset(forWidth width: CGFloat) -> CGFloat {
        frame?.form(forWidth: width).inset ?? 14
    }
}
