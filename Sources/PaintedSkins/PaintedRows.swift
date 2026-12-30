import SwiftUI

// Rows and bar items of a painted page or sheet (tabletop-kit#202). Each paints by the page's skin (`@PageSkin`);
// Flat, each is the system's own.

/// A row with a label and a value nobody types: "Org Play ID, 123456". Painted, the label in the accent and the value
/// in full ink, read as one element with both, as the system's own row is. Flat, `LabeledContent` itself.
public struct PaintedLabeledValue: View {
    private let title: String
    private let value: String
    @PageSkin private var skin

    public init(_ title: String, value: String) {
        self.title = title
        self.value = value
    }

    public var body: some View {
        if skin == nil {
            LabeledContent(title, value: value)
        } else {
            LabeledContent {
                Text(value).paintedValue()
            } label: {
                Text(title).paintedLabel()
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// A level in the skin's number box, as a level menu shows it. The box reaches past the number and takes no room above
/// or below it. Flat, the number in the rows' type.
public struct PaintedLevelBox: View {
    private let level: Int

    public init(level: Int) {
        self.level = level
    }

    public var body: some View {
        Text("\(level)")
            .font(PaintedType.label)
            .monospacedDigit()
            .frame(minWidth: 16)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .skinNumberBox { $0 }
            .padding(.vertical, -3)
    }
}

/// A switch in a form row, its label in the face's accent and the switch in its tint. VoiceOver and UI tests find it by
/// its title. Flat, `Toggle(title, isOn:)`.
public struct PaintedToggle: View {
    private let title: String
    @Binding private var isOn: Bool

    public init(_ title: String, isOn: Binding<Bool>) {
        self.title = title
        _isOn = isOn
    }

    public var body: some View {
        Toggle(isOn: $isOn) { Text(title).paintedLabel() }
            .paintedAccent(font: .system)
    }
}

/// A menu's label: its title, and painted, the chevron that says it opens, which VoiceOver doesn't read. Use it with
/// `paintedMenu()` on the `Menu`. On the iPad and iPhone it fills its row, so the menu opens from anywhere along it.
public struct PaintedMenuTitle: View {
    private let title: String
    @PageSkin private var skin

    public init(_ title: String) {
        self.title = title
    }

    public var body: some View {
        if skin == nil {
            Text(title).fillingRow()
        } else {
            HStack(spacing: 4) {
                Text(title)
                MenuChevron().accessibilityHidden(true)
            }
            .fillingRow()
        }
    }
}

/// A painted sheet's Cancel, Add or Save in the bar, its button on the skin's plate:
/// `PaintedBarItem(.cancellationAction) { Button(…).paintedButton() }`. On iOS 26 the bar would put the plate in a
/// glass capsule of its own, sized for an icon, and cut its words to "Ca…": here the plate is its own background and
/// as wide as its words. Flat, a `ToolbarItem` as before.
///
/// A Mac sheet has room for one `.confirmationAction` or `.primaryAction` button: on macOS 27.3 a further one isn't
/// shown, without a warning. Give that one `.automatic`, which puts it at the lower left.
public struct PaintedBarItem<Content: View>: ToolbarContent {
    private let placement: ToolbarItemPlacement
    private let content: Content
    @PageSkin private var skin

    public init(_ placement: ToolbarItemPlacement, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
    }

    public var body: some ToolbarContent {
        #if os(iOS)
        if #available(iOS 26, *) {
            item.sharedBackgroundVisibility(skin == nil ? .automatic : .hidden)
        } else {
            item
        }
        #else
        item
        #endif
    }

    private var item: some ToolbarContent {
        ToolbarItem(placement: placement) {
            if skin == nil {
                content
            } else {
                content.fixedSize()
            }
        }
    }
}

private extension View {
    /// On the iPad and iPhone, as wide as its row, so that as a menu's label in a form or a list it opens the menu from
    /// anywhere along the row, not only from its words. A Mac's menu is a button of its own size.
    func fillingRow() -> some View {
        #if os(iOS)
        frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        #else
        self
        #endif
    }
}
