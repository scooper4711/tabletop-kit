import ArtPieces
import SwiftUI

// Buttons on a painted page or sheet (tabletop-kit#202): the skin's plates, and the palette's red where the system's
// doesn't read. Each paints by the page's skin (`@PageSkin`); Flat, each is the button as it was.

/// What a painted button is for.
public enum PaintedButtonKind: Sendable, CaseIterable {
    /// Any button: the skin's plate.
    case plain
    /// The one main action of a sheet or a form.
    case primary
    /// Deleting or leaving something: the palette's darker plate, with red ink.
    case destructive

    /// The plate it is drawn on in a palette's skin.
    func role(in palette: SkinPalette) -> SkinButtonRole {
        switch self {
        case .plain: .plain
        case .primary: .primary
        case .destructive: .tinted(palette.destructivePlate)
        }
    }

    /// The ink on its plate; nil for the plate's own.
    func ink(in palette: SkinPalette) -> HexColor? {
        self == .destructive ? palette.destructiveInk : nil
    }
}

extension View {
    /// A button on the skin's plate. Flat, as it is, with the style its row gives it.
    @_disfavoredOverload
    public func paintedButton(_ kind: PaintedButtonKind = .plain) -> some View {
        modifier(PaintedButton(kind: kind))
    }

    /// A destructive control straight on a section's face, such as a row's remove icon: the palette's red that reads
    /// there, where the system's doesn't.
    @_disfavoredOverload
    public func paintedDanger() -> some View {
        modifier(PaintedDanger())
    }
}

private struct PaintedButton: ViewModifier {
    let kind: PaintedButtonKind
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let palette = skin?.palette {
            if let ink = kind.ink(in: palette) {
                content.buttonStyle(InkedPlateStyle(role: kind.role(in: palette), ink: ink.color))
            } else {
                content.skinButton(kind.role(in: palette)) { $0 }
            }
        } else {
            content
        }
    }
}

/// The kit's plate with the label in an ink of its own: a plate's own ink is white. The button underneath stays the
/// kit's painted one, so its size, its pressed look and its outline are the same. Disabled, it has no plate, so the
/// label takes the kit's disabled ink instead of the one made for the plate (tabletop-kit#197). It is a second
/// `Button` made inside the style: if a UI test stops finding such a button by its identifier, look here first.
private struct InkedPlateStyle: PrimitiveButtonStyle {
    let role: SkinButtonRole
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            PlateInkedLabel(label: configuration.label, ink: ink)
        }
        .skinButton(role) { $0 }
    }
}

/// A label in the plate's ink while its button can be used; otherwise as it is, for the disabled look to ink.
private struct PlateInkedLabel: View {
    let label: PrimitiveButtonStyleConfiguration.Label
    let ink: Color
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        if isEnabled {
            label.foregroundStyle(ink)
        } else {
            label
        }
    }
}

private struct PaintedDanger: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let palette = skin?.palette {
            content.buttonStyle(DangerInkStyle(ink: palette.danger.color))
        } else {
            content
        }
    }
}

/// A borderless button whose label is in the given ink: a destructive button's own red comes from its style, which a
/// foreground style set outside the button doesn't reach. A second `Button` inside a style, as `InkedPlateStyle` is.
private struct DangerInkStyle: PrimitiveButtonStyle {
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label.foregroundStyle(ink)
        }
        .buttonStyle(.borderless)
    }
}
