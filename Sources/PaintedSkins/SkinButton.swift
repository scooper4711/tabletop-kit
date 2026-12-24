import ArtPieces
import SwiftUI

/// What a button is for, which decides its face.
public enum SkinButtonRole: Sendable, Hashable {
    case plain
    case primary
    case tinted(HexColor)

    var slot: SkinSlot {
        switch self {
        case .plain: return .button
        case .primary: return .buttonPrimary
        case .tinted: return .buttonTinted
        }
    }

    var tint: SkinTint {
        guard case .tinted(let color) = self else { return .standard }
        return .color(color)
    }

    /// How heavy a disabled button's outline is. A primary button's is heavier, so a disabled toggle still shows
    /// whether it is on.
    var unavailableLine: CGFloat {
        self == .primary ? 2.5 : 1.5
    }
}

extension View {
    /// Paints a button. Flat applies the style it has in the app:
    /// `.skinButton(.primary) { $0.buttonStyle(.borderedProminent) }`. Painted, it measures what a bordered button
    /// does, at any control size. Disabled, it is an outline in the quiet ink of the face it lies on, without its
    /// plate; so are a disabled toggle and menu.
    public func skinButton<Flat: View>(_ role: SkinButtonRole, @ViewBuilder flat: (Self) -> Flat) -> some View {
        SkinButtonFaced(role: role, content: self, flat: flat(self))
    }

    /// Paints a toggle shown as a button: in the primary button's face while it is on, as a button's style can't tell.
    /// Flat applies what it has in the app: `.skinToggle { $0.toggleStyle(.button) }`.
    public func skinToggle<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        SkinToggleFaced(content: self, flat: flat(self))
    }

    /// Paints a menu. Painted, it measures what a bordered menu does, with the arrow a Mac's has.
    /// In a toolbar on iOS 27, a `Label` as the menu's label draws nothing: give it an image and a text in an `HStack`
    /// (tabletop-kit#208).
    public func skinMenu<Flat: View>(_ role: SkinButtonRole, @ViewBuilder flat: (Self) -> Flat) -> some View {
        SkinMenuFaced(role: role, content: self, flat: flat(self))
    }
}

private struct SkinButtonFaced<Content: View, Flat: View>: View {
    let role: SkinButtonRole
    let content: Content
    let flat: Flat
    @Environment(\.skin) private var skin

    var body: some View {
        if let face = skin.face(role.slot) {
            content.buttonStyle(SkinButtonStyle(face: face, role: role))
        } else {
            flat
        }
    }
}

private struct SkinMenuFaced<Content: View, Flat: View>: View {
    let role: SkinButtonRole
    let content: Content
    let flat: Flat
    @Environment(\.skin) private var skin

    var body: some View {
        if let face = skin.face(role.slot) {
            content.menuStyle(.button).buttonStyle(SkinMenuStyle(face: face, role: role))
        } else {
            flat
        }
    }
}

private struct SkinToggleFaced<Content: View, Flat: View>: View {
    let content: Content
    let flat: Flat
    @Environment(\.skin) private var skin

    var body: some View {
        if let off = skin.face(.button), let on = skin.face(.buttonPrimary) {
            content.toggleStyle(SkinToggleStyle(on: on, off: off))
        } else {
            flat
        }
    }
}

/// A painted toggle. VoiceOver and UI tests get the system's, with its value.
struct SkinToggleStyle: ToggleStyle {
    let on: SkinFace
    let off: SkinFace

    func makeBody(configuration: Configuration) -> some View {
        Button(action: { configuration.isOn.toggle() }, label: { configuration.label })
            .buttonStyle(configuration.isOn ? SkinButtonStyle(face: on, role: .primary)
                         : SkinButtonStyle(face: off, role: .plain))
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.button)
            }
    }
}

/// A painted button. A hidden system button gives it its size, since a style of one's own loses the system's padding;
/// that button takes no taps, and not the painted one's keyboard shortcut either.
struct SkinButtonStyle: ButtonStyle {
    let face: SkinFace
    let role: SkinButtonRole

    func makeBody(configuration: Configuration) -> some View {
        Button(action: {}, label: { configuration.label })
            .buttonStyle(.bordered)
            .keyboardShortcut(nil)
            .modifier(SkinMeasure())
            .overlay {
                configuration.label.modifier(SkinButtonPaint(face: face, role: role,
                                                             isPressed: configuration.isPressed))
            }
            .contentShape(Rectangle())
    }
}

/// A painted menu, sized by a hidden system menu.
struct SkinMenuStyle: ButtonStyle {
    let face: SkinFace
    let role: SkinButtonRole

    func makeBody(configuration: Configuration) -> some View {
        Menu(content: { Text(verbatim: "") }, label: { configuration.label })
            .menuStyle(.button)
            .buttonStyle(.bordered)
            .modifier(SkinMeasure())
            .overlay {
                label(configuration).modifier(SkinButtonPaint(face: face, role: role,
                                                              isPressed: configuration.isPressed))
            }
            .contentShape(Rectangle())
    }

    private func label(_ configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.label
            #if os(macOS)
            Image(systemName: "chevron.down").imageScale(.small)
            #endif
        }
    }
}

/// Leaves only a view's size.
private struct SkinMeasure: ViewModifier {
    func body(content: Content) -> some View {
        content
            .hidden()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// A button's face and ink around its label, darker while pressed. A disabled one has no plate: a faded plate under a
/// faded title, as it was, left the title below 4.5 to 1 on a bright plate (tabletop-kit#197).
private struct SkinButtonPaint: ViewModifier {
    let face: SkinFace
    let role: SkinButtonRole
    let isPressed: Bool
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        if isEnabled {
            content
                .modifier(SkinInked(face: face))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { SkinFaceView(face.layers, tint: role.tint) }
                .overlay { SkinOutline(face: face) }
                .brightness(isPressed ? -0.12 : 0)
        } else {
            content.modifier(SkinUnavailablePlate(lineWidth: role.unavailableLine))
        }
    }
}

/// A button that can't be used now: its label, and an outline where its plate would be, both at full strength in the
/// quiet ink of what the button lies on. A label that sets a color of its own keeps it.
private struct SkinUnavailablePlate: ViewModifier {
    let lineWidth: CGFloat

    func body(content: Content) -> some View {
        content
            .foregroundStyle(SkinUnavailableInk())
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(SkinUnavailableInk(), lineWidth: lineWidth) }
    }
}

/// The ink of something that can't be used now: the quiet ink of the face it is drawn on, which reads on that face
/// at 4.5 to 1 as every ink does. On no face it is the background's, where a painted page's content lies; a skin
/// without a background leaves the system's secondary color.
struct SkinUnavailableInk: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color {
        Self.ink(in: environment)?.color ?? .secondary
    }

    static func ink(in environment: EnvironmentValues) -> HexColor? {
        (environment.skinInk ?? environment.skin.face(.background)?.ink)?.secondary
    }
}
