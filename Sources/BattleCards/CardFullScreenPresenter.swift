import SwiftUI

extension View {
    /// Shows a battle card full screen over this view, which needn't show the card itself: a page with a button that
    /// opens it. It opens on the front and flips to the back, if it `hasBack`. Its icon, a pinch in or Escape
    /// closes it.
    ///
    /// Keep `isPresented` in the page's own `@State`: a cover doesn't reset it when the page is left, so a flag held
    /// elsewhere would reopen the card. In a host the card is drawn when it opens and when `hasBack` changes: give the
    /// page a new identity (`.id(_:)`) when its card's content changes.
    public func battleCardFullScreen(
        isPresented: Binding<Bool>, hasBack: Bool = true, @ViewBuilder front: @escaping () -> some View,
        @ViewBuilder back: @escaping () -> some View
    ) -> some View {
        modifier(CardFullScreenPresenter(isPresented: isPresented, hasBack: hasBack) {
            OpenedCard(front: front(), back: back(), hasBack: hasBack) { isPresented.wrappedValue = false }
        })
    }
}

/// A card opened without one on the page, so its flip lasts as long as it is open.
private struct OpenedCard<Front: View, Back: View>: View {
    let front: Front
    let back: Back
    let hasBack: Bool
    let close: () -> Void
    @State private var isFlipped = false

    var body: some View {
        FullScreenCard(front: front, back: back, hasBack: hasBack, isFlipped: $isFlipped, close: close)
    }
}

/// Shows a card full screen: on the Mac in the window's host, elsewhere or without a host as a cover.
struct CardFullScreenPresenter<Card: View>: ViewModifier {
    @Binding var isPresented: Bool
    let hasBack: Bool
    @ViewBuilder let card: () -> Card
    @State private var owner = UUID()
    @Environment(\.cardFullScreenHost) private var host
    @Environment(\.glossary) private var glossary
    @Environment(\.cardArt) private var cardArt
    @Environment(\.artPictureLoader) private var artLoader

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented, initial: true, updateHost)
            .onChange(of: hasBack, redrawInHost)
            .onDisappear(perform: closeInHost)
            .cardFullScreenCover(isPresented: isUsingCover ? $isPresented : .constant(false), content: card)
    }

    private var isUsingCover: Bool {
        #if os(macOS)
        host == nil
        #else
        true
        #endif
    }

    /// The host is outside the card, so the card's environment goes with it.
    private func updateHost() {
        guard !isUsingCover, let host else { return }
        guard isPresented else {
            host.dismiss(for: owner)
            return
        }
        host.present(hostedCard, for: owner)
    }

    private var hostedCard: some View {
        card().environment(\.glossary, glossary).environment(\.cardArt, cardArt)
            .environment(\.artPictureLoader, artLoader)
    }

    /// The host keeps the card as it was when it opened, so it is told when the card gets or loses its back.
    private func redrawInHost() {
        guard !isUsingCover else { return }
        host?.redraw(hostedCard, for: owner)
    }

    /// The host outlives the page, which may be left (by a menu's Back) while its card is open. A cover closes itself.
    /// The flag is left alone when another page's card has taken over: the two may share it.
    private func closeInHost() {
        guard !isUsingCover, let host, host.dismiss(for: owner) else { return }
        isPresented = false
    }
}
