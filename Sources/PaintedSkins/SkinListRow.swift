import ArtPieces
import SwiftUI

extension View {
    /// Paints a row of a native `List`, behind the row's whole width. Insets and size stay the list's.
    ///
    /// The row reads `\.skin` where it is and hands it to its background, which sees only what is set above the list:
    /// so each section of a list can wear its own skin. `ground` is the slot the list lies on. Its color goes under
    /// the face, so that the system's own selection doesn't show around it.
    public func skinListRow<Flat: View>(_ state: SkinRowState, look: SkinRowLook = .plate,
                                        tint: SkinTint = .standard, on ground: SkinSlot = .background,
                                        @ViewBuilder flat: (Self) -> Flat) -> some View {
        SkinListRow(slot: look.slot(state), tint: tint, ground: ground, content: self, flat: flat(self))
    }
}

private struct SkinListRow<Content: View, Flat: View>: View {
    let slot: SkinSlot
    let tint: SkinTint
    let ground: SkinSlot
    let content: Content
    let flat: Flat
    @Environment(\.skin) private var skin

    var body: some View {
        if let face = skin.face(slot) {
            content
                .modifier(SkinInked(face: face.tinted(tint)))
                .listRowBackground(background(face))
        } else {
            flat
        }
    }

    private func background(_ face: SkinFace) -> some View {
        SkinFaceView(face.layers, tint: tint)
            .background(skin.face(ground)?.ground.color ?? .clear)
            .overlay { SkinOutline(face: face.tinted(tint)) }
            .environment(\.skin, skin)
    }
}
