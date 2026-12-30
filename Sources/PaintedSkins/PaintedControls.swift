import ArtPieces
import SwiftUI

// The inks and controls of a painted page or sheet (tabletop-kit#202, from Turnkeeper's #336). Each paints by the
// page's skin (`@PageSkin`, `PaintedPage.swift`); Flat, and off a painted page, each returns what it was given, so a
// screen reads the same in both styles. On a face: a row's label `paintedLabel()`, its value `paintedValue()`, small
// print `quiet()`. Never `.foregroundStyle(.secondary)` on a face: half an ink isn't readable there. Every text field
// gets a `paintedPrompt(on:)`, since the system's gray is too faint in a well.
//
// The helpers are disfavored, so that an app's own copy of one (Turnkeeper's, until it adopts these) is the one it
// calls, without an ambiguity.

/// The type of what a painted page says about its rows: Roboto Condensed Bold, as the battle cards' and Turnkeeper's
/// planner rows. The app bundles the font (`Fonts.register(from:)` in BattleCards); without it, the system's.
public enum PaintedType {
    /// The font's PostScript name, BattleCards' `FontName.condensedBold`, which this module doesn't import.
    static let fontName = "RobotoCondensed-Bold"

    /// The body text's size on the platform.
    #if os(macOS)
    static let bodySize: CGFloat = 13
    #else
    static let bodySize: CGFloat = 17
    #endif

    /// A row's label, a painted menu's and a control's in the accent.
    public static let label = Font.custom(fontName, size: bodySize, relativeTo: .body)
    /// A section's header.
    public static let header = Font.custom(fontName, size: bodySize + 2, relativeTo: .headline)
    /// A chip's words.
    public static let chip = Font.custom(fontName, size: bodySize - 2, relativeTo: .subheadline)
}

/// The type a control in the accent writes its own text in (`paintedAccent(font:)`).
public enum PaintedAccentFont: Sendable, CaseIterable {
    /// The painted rows' type, as a label's: for a menu `Picker` in a row, whose chosen value then reads as a painted
    /// menu's, or an icon-only `Menu`.
    case rows
    /// The type the control has, for one whose label is a row's own text, such as a stepper's or a switch's, or a
    /// `Picker` whose choice is set apart from its label.
    case system

    /// The font it sets; nil to keep the control's.
    var font: Font? {
        switch self {
        case .rows: PaintedType.label
        case .system: nil
        }
    }
}

extension View {
    /// A row's label on a face: the face's accent, in the painted rows' type.
    @_disfavoredOverload
    public func paintedLabel() -> some View {
        modifier(PaintedLabel())
    }

    /// A row's value on a face, in the face's full ink: a form grays a value, and half an ink isn't readable.
    @_disfavoredOverload
    public func paintedValue() -> some View {
        skinInk(.primary) { $0 }
    }

    /// A control the system tints, in the face's accent, as the system's blue doesn't read on every face: a menu
    /// `Picker` in a row (its label a `Text(…).paintedLabel()`), an icon-only `Menu`, a stepper, a switch or an icon
    /// button. `font` says whether it also takes the painted rows' type.
    @_disfavoredOverload
    public func paintedAccent(font: PaintedAccentFont = .rows) -> some View {
        modifier(PaintedAccent(font: font))
    }

    /// A text field in the skin's well: paper inset in Parchment, dark glass in Starship. The well reaches a little
    /// past the field and takes no room.
    @_disfavoredOverload
    public func paintedField() -> some View {
        modifier(PaintedField())
    }

    /// A `Menu` with a text label, as accent text with a chevron and no bezel, on the Mac too. On iOS its label
    /// brings the chevron (`MenuChevron`, or `PaintedMenuTitle`). In a toolbar on iOS 27, a `Label` as the menu's
    /// label draws nothing: give it an image and a text in an `HStack` (tabletop-kit#208).
    @_disfavoredOverload
    public func paintedMenu() -> some View {
        modifier(PaintedMenu())
    }
}

extension Text {
    /// A text field's prompt in a painted well: the well's quiet ink at full strength, which reads at 4.5 to 1, and
    /// italic, which tells it from what is typed. A field with a hidden label has only its prompt for a name. `skin`
    /// is the field's `@PageSkin`, or a `PageSkinReader`'s.
    ///
    /// `font` is the field's own, where it has one other than the body's: `paintedPrompt(on: skin, font: .title2)`.
    /// Only the Mac reads it. Its placeholder drops `italic()` from a text but keeps a slanted font, and that font
    /// replaces the field's.
    @_disfavoredOverload
    public func paintedPrompt(on skin: Skin?, font: Font = .body) -> Text {
        guard let ink = PaintedInk.prompt(on: skin) else { return self }
        let inked = foregroundStyle(ink.color)
        #if os(macOS)
        return inked.font(font.italic())
        #else
        return inked.italic()
        #endif
    }
}

/// The inks the painted controls pick.
enum PaintedInk {
    /// A prompt's: the well's quiet ink; none off a painted page or without a well.
    static func prompt(on skin: Skin?) -> HexColor? {
        skin?.face(.field)?.ink.secondary
    }
}

/// The chevron that marks a text label as a pop-up menu on the iPad and iPhone: up and down as the system's, and a
/// single one on a painted page. The Mac draws its own indicator on a menu, and `paintedMenu()` its painted one, so
/// there it is nothing.
public struct MenuChevron: View {
    #if !os(macOS)
    @PageSkin private var skin
    #endif

    public init() {}

    public var body: some View {
        #if !os(macOS)
        Image(systemName: skin == nil ? "chevron.up.chevron.down" : "chevron.down").imageScale(.small)
        #endif
    }
}

private struct PaintedLabel: ViewModifier {
    @PageSkin private var skin
    @Environment(\.skinInk) private var ink

    func body(content: Content) -> some View {
        if skin != nil, let ink {
            content.font(PaintedType.label).foregroundStyle(ink.accent.color)
        } else {
            content
        }
    }
}

private struct PaintedAccent: ViewModifier {
    let font: PaintedAccentFont
    @PageSkin private var skin
    @Environment(\.skinInk) private var ink

    func body(content: Content) -> some View {
        if skin != nil, let ink {
            if let rowsFont = font.font {
                content.font(rowsFont).tint(ink.accent.color)
            } else {
                content.tint(ink.accent.color)
            }
        } else {
            content
        }
    }
}

private struct PaintedField: ViewModifier {
    /// How far the well reaches past the field: less than half the room between two fields of a row.
    private static let reach = EdgeInsets(top: 3, leading: 5, bottom: 3, trailing: 5)
    private static let pulledBack = EdgeInsets(top: -3, leading: -5, bottom: -3, trailing: -5)
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin?.face(.field) == nil {
            content
        } else {
            content.padding(Self.reach).skinFace(.field) { $0 }.padding(Self.pulledBack)
        }
    }
}

private struct PaintedMenu: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin == nil {
            content
        } else {
            content.menuStyle(.button).buttonStyle(PaintedMenuStyle())
        }
    }
}

/// A menu's label as it is, in the accent of the face it is on. The Mac's own arrow goes with its bezel, so the
/// chevron is drawn here; on iOS the label brings its own (`MenuChevron`).
private struct PaintedMenuStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PaintedMenuLabel(configuration: configuration)
    }
}

private struct PaintedMenuLabel: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.skinInk) private var ink
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 4) {
            configuration.label
            #if os(macOS)
            Image(systemName: "chevron.down").imageScale(.small).accessibilityHidden(true)
            #endif
        }
        .font(PaintedType.label)
        .modifier(PaintedMenuInk(accent: ink?.accent.color ?? .accentColor, isEnabled: isEnabled))
        .opacity(configuration.isPressed ? 0.6 : 1)
        .contentShape(Rectangle())
    }
}

/// A menu's ink: the accent, or while it can't be used the kit's disabled ink, which reads on the face where a
/// faded accent wouldn't (tabletop-kit#197).
private struct PaintedMenuInk: ViewModifier {
    let accent: Color
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content.foregroundStyle(accent)
        } else {
            content.foregroundStyle(SkinUnavailableInk())
        }
    }
}
