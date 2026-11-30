import ArtPieces
import SwiftUI

/// The components. Each takes the app's own flat drawing, and shows exactly that when the skin has no face for its
/// slot: `.skinBar { $0.background(.bar) }`. Painted, the flat drawing isn't there, so it should only draw: padding,
/// frames and fonts go on the view before it, or the two styles would measure differently.
///
/// A component sets the ink and the color scheme of what is inside it. Attach a sheet or a popover outside it, or
/// the sheet takes that color scheme too.
extension View {
    /// Any slot's face behind a view: what an app's own slots use.
    public func skinFace<Flat: View>(_ slot: SkinSlot, tint: SkinTint = .standard,
                                     @ViewBuilder flat: (Self) -> Flat) -> some View {
        SkinFaced(slot: slot, tint: tint, content: self, flat: flat(self))
    }

    /// A bar along an edge of a screen.
    public func skinBar<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        skinFace(.bar, flat: flat)
    }

    /// What a bar calls the screen, on a ribbon stretched to it. The ribbon takes no space.
    public func skinTitle<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        skinFace(.title, flat: flat)
    }

    /// A card or a pane of any height.
    public func skinPanel<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        skinFace(.panel, flat: flat)
    }

    /// A row of a list to pick from.
    public func skinRow<Flat: View>(_ state: SkinRowState, @ViewBuilder flat: (Self) -> Flat) -> some View {
        skinFace(state.slot, flat: flat)
    }

    /// A box around a number.
    public func skinNumberBox<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        skinFace(.numberBox, flat: flat)
    }

    /// Art in a frame, cut to the frame's shape. The frame overlaps outward and takes no space.
    public func skinPortrait<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        skinFace(.portrait, flat: flat)
    }

    /// A small label. Its tint has to be readable under white text (`SkinFace.leastContrast`).
    public func skinChip<Flat: View>(_ tint: SkinTint = .standard,
                                     @ViewBuilder flat: (Self) -> Flat) -> some View {
        skinFace(.chip, tint: tint, flat: flat)
    }
}
