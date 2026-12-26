import SwiftUI

/// What a painted page does with the bar over it (tabletop-kit#152).
public enum SkinPageBar: Sendable {
    /// The navigation bar, and the Mac's window toolbar, in the skin's bar color.
    case painted
    /// The bar stays clear over the background, in light ink on iOS: a filled one would cover the iPad's large title,
    /// or a Mac toolbar that spans a column of another look. The page takes the color scheme of the skin's background,
    /// so that the system's own text over it, such as the large title, reads in light mode too. Before iOS 26 the bar
    /// has the background's color, without its picture.
    case clear
}

// The helpers are disfavored: an app that still has its own copy of one (Chronicle Keeper's and Turnkeeper's, before
// they adopt these) calls its own instead of meeting an ambiguity, so a minor release doesn't break its build.
extension View {
    /// Small, secondary text: the face's own quiet ink, as half of a painted ink isn't readable. Flat, `.secondary`.
    @_disfavoredOverload
    public func quiet() -> some View {
        skinInk(.secondary) { $0.foregroundStyle(.secondary) }
    }

    /// The skin's background behind a page, with the scroll background hidden, and the bar over it. Flat is left as
    /// it is.
    ///
    /// Attach a sheet that the bar's button or menu opens to the page, not to the toolbar item: from there, the light
    /// tint of the painted bar's items reaches the sheet, white on white (tabletop-kit#207). Where it has to stay on
    /// the item, reset the tint on the sheet's content with `.tint(nil)` or `systemLook()`.
    @_disfavoredOverload
    public func skinnedPage(bar: SkinPageBar = .painted) -> some View {
        modifier(SkinnedPage(bar: bar))
    }

    /// The system's own look, for a sheet opened from inside a painted face: its ground is the system's, so the face's
    /// skin, ink, tint and color scheme must not reach it. Text levels, links and buttons get the system's own colors
    /// back. Flat is left as it is. The color scheme comes back only where `recordingDeviceColorScheme()` is applied
    /// above the face.
    @_disfavoredOverload
    public func systemLook() -> some View {
        modifier(SystemLook())
    }

    /// Keeps the device's color scheme for `systemLook()`, where a painted face inside may change it. Apply it where
    /// the skin is set.
    @_disfavoredOverload
    public func recordingDeviceColorScheme() -> some View {
        modifier(RecordingDeviceColorScheme())
    }
}

extension EnvironmentValues {
    /// The device's color scheme, recorded above a face that may change it; nil where nothing recorded it.
    @Entry public var deviceColorScheme: ColorScheme?
}

private struct SkinnedPage: ViewModifier {
    let bar: SkinPageBar
    @Environment(\.skin) private var skin
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content
        } else {
            let page = content
                .scrollContentBackground(.hidden)
                .background { SkinBackground { Color.clear }.ignoresSafeArea() }
            switch (bar, skin.face(.bar)) {
            case (.painted, let face?): page.paintedBar(face.ground.color)
            // The page's color scheme too: in light mode iOS would draw the large title black on a dark page
            // (tabletop-kit#187).
            default:
                page.clearBar(skin.clearBarScheme, over: skin.face(.background)?.ground.color ?? .clear)
                    .environment(\.colorScheme, skin.face(.background)?.colorScheme ?? scheme)
            }
        }
    }
}

extension Skin {
    /// The color scheme of a clear bar's title: what reads on the background behind it.
    var clearBarScheme: ColorScheme { face(.background)?.colorScheme ?? .dark }
}

private extension View {
    func paintedBar(_ color: Color) -> some View {
        #if os(iOS)
        toolbarBackground(color, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        #else
        toolbarBackground(color, for: .windowToolbar)
            .toolbarBackground(.visible, for: .windowToolbar)
            .toolbarColorScheme(.dark, for: .windowToolbar)
        #endif
    }

    @ViewBuilder func clearBar(_ scheme: ColorScheme, over ground: Color) -> some View {
        #if os(iOS)
        if #available(iOS 26, *) {
            toolbarColorScheme(.dark, for: .navigationBar)
        } else {
            // The bar takes a color scheme only while its background shows: without one, iOS 18 draws the large title
            // black on a dark page in light mode, unless the whole app is dark. In the page's own color, since the
            // system draws a gray band behind a clear one; the large title stays in front of it.
            toolbarBackground(ground, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbarColorScheme(scheme, for: .navigationBar)
        }
        #else
        self
        #endif
    }
}

private struct SystemLook: ViewModifier {
    @Environment(\.skin) private var skin
    @Environment(\.deviceColorScheme) private var deviceScheme
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content
        } else {
            content
                // Takes the face's ink away, where a style in its place, `Color.primary` too, would also be the color
                // of everything that has one of its own: a link, a borderless button, a form's gray text and a
                // destructive button's red (tabletop-kit#201). `foregroundStyle` can only set a style, and the
                // hierarchical `.primary` is the first level of the face's ink.
                .foregroundColor(nil)
                .tint(nil)
                .environment(\.skinInk, nil)
                .environment(\.skin, .flat)
                .environment(\.colorScheme, deviceScheme ?? scheme)
        }
    }
}

private struct RecordingDeviceColorScheme: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.environment(\.deviceColorScheme, scheme)
    }
}
