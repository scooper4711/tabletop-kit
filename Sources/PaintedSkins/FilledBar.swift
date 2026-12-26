import SwiftUI

extension View {
    /// The navigation bar over a page, and the Mac's window toolbar, filled with `ground`, with its title and buttons
    /// in what reads on `scheme`. They stay that way after Back on iOS 18 too (see `BarSetAgain`).
    public func filledBar(_ ground: Color, scheme: ColorScheme) -> some View {
        #if os(iOS)
        modifier(BarSetAgain(ground: ground, scheme: scheme))
        #else
        toolbarBackground(ground, for: .windowToolbar)
            .toolbarBackground(.visible, for: .windowToolbar)
            .toolbarColorScheme(scheme, for: .windowToolbar)
        #endif
    }
}

/// How far a bar's ground is from opaque, by the number of pages that have gone: a change SwiftUI sees and nobody else
/// does, at most a quarter of one step of a color. It differs after any one to fifteen pages, so also when several go
/// at once, as with a long press on Back.
enum BarNudge {
    private static let values = 16

    static func opacity(pagesGone: Int) -> Double {
        1 - Double(pagesGone % values) / 16_000
    }
}

#if os(iOS)
/// A filled navigation bar that is set again whenever a page with one has gone.
///
/// iOS 18 has a fault: after Back within a navigation stack the bar forgets its color scheme within half a second,
/// though the page still asks for it, so in light mode the title is black on a dark bar and the back button blue. Seen
/// on iOS 18.3, and not on 26.2, 26.4, 26.5 or 27.2 (chronicle-keeper#296). SwiftUI sets a bar again only when
/// something about it changes, hence `BarNudge`. Tried and too early or too late: `onAppear`, and
/// a fixed wait, which a slow swipe outlasts.
///
/// Back from a page without such a bar isn't covered: no app opens one from a page that has it (December 2026). All of
/// this can go when iOS 18 is no longer supported.
private struct BarSetAgain: ViewModifier {
    let ground: Color
    let scheme: ColorScheme

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            filled(content, ground)
        } else {
            filled(content, ground.opacity(BarNudge.opacity(pagesGone: PagesGone.shared.count)))
                .onDisappear { PagesGone.shared.count += 1 }
        }
    }

    private func filled(_ content: Content, _ ground: Color) -> some View {
        content
            .toolbarBackground(ground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(scheme, for: .navigationBar)
    }
}

/// How many pages with a filled bar have left the screen since the app started.
@Observable @MainActor
private final class PagesGone {
    static let shared = PagesGone()
    var count = 0
}
#endif
