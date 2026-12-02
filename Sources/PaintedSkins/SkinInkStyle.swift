import ArtPieces
import SwiftUI

private struct SkinInkKey: EnvironmentKey {
    static let defaultValue: SkinInk? = nil
}

extension EnvironmentValues {
    /// The ink of the painted face a view is on; nil on the app's own drawing.
    public var skinInk: SkinInk? {
        get { self[SkinInkKey.self] }
        set { self[SkinInkKey.self] = newValue }
    }
}

extension View {
    /// Gives text one of the inks of the face it is on, or the app's own style where there is none:
    /// `.skinInk(.secondary) { $0.foregroundStyle(.secondary) }`.
    ///
    /// Secondary text and a `Link` need it. A text's own `.foregroundStyle(.secondary)` is half the primary ink,
    /// which isn't readable on a face, and a link takes the primary ink. Links inside a text's Markdown take the
    /// accent by themselves.
    public func skinInk<Flat: View>(_ role: SkinInkRole, @ViewBuilder flat: (Self) -> Flat) -> some View {
        SkinInkRoled(role: role, content: self, flat: flat(self))
    }

    /// Gives a view the ink of a slot's face without painting the face: text straight on the background.
    public func skinInk(on slot: SkinSlot) -> some View {
        modifier(SkinInkOn(slot: slot))
    }
}

private struct SkinInkRoled<Content: View, Flat: View>: View {
    let role: SkinInkRole
    let content: Content
    let flat: Flat
    @Environment(\.skinInk) private var ink

    var body: some View {
        if let ink {
            content.foregroundStyle(ink[role].color)
        } else {
            flat
        }
    }
}

private struct SkinInkOn: ViewModifier {
    let slot: SkinSlot
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if let face = skin.face(slot) {
            content.modifier(SkinInked(face: face))
        } else {
            content
        }
    }
}
