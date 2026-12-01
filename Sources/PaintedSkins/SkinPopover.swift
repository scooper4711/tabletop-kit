import SwiftUI

extension View {
    /// Paints the ground of a popover or a sheet, from its content: `.popover { Note().skinPopover { $0 } }`. Its edge
    /// and its arrow stay the system's, and it measures what it does in Flat.
    public func skinPopover<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        SkinPopoverFaced(content: self, flat: flat(self))
    }
}

private struct SkinPopoverFaced<Content: View, Flat: View>: View {
    let content: Content
    let flat: Flat
    @Environment(\.skin) private var skin

    var body: some View {
        if let face = skin.face(.popover) {
            content
                .modifier(SkinInked(face: face))
                .presentationBackground {
                    SkinFaceView(face.layers)
                        .background(face.ground.color)
                        .clipped()
                        .ignoresSafeArea()
                        .environment(\.skin, skin)
                }
        } else {
            flat
        }
    }
}
