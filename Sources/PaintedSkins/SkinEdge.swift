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
}
