import SwiftUI

extension View {
    /// Shows a battle card full screen over this view, which needn't show the card itself: a page with a button that
    /// opens it. It opens on the front and flips to the back, and its icon, a pinch in or Escape closes it.
    public func battleCardFullScreen(
        isPresented: Binding<Bool>, @ViewBuilder front: @escaping () -> some View,
        @ViewBuilder back: @escaping () -> some View
    ) -> some View {
        modifier(CardFullScreenPresenter(isPresented: isPresented) {
            OpenedCard(front: front(), back: back()) { isPresented.wrappedValue = false }
        })
    }
}

/// A card opened without one on the page, so its flip lasts as long as it is open.
private struct OpenedCard<Front: View, Back: View>: View {
    let front: Front
    let back: Back
    let close: () -> Void
    @State private var isFlipped = false

    var body: some View {
        FullScreenCard(front: front, back: back, hasBack: true, isFlipped: $isFlipped, close: close)
    }
}

/// Shows a card full screen: on the Mac in the window's host, elsewhere or without a host as a cover.
struct CardFullScreenPresenter<Card: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder let card: () -> Card
    @Environment(\.cardFullScreenHost) private var host
    @Environment(\.glossary) private var glossary
    @Environment(\.cardArt) private var cardArt
    @Environment(\.artPictureLoader) private var artLoader

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented, initial: true) { wasPresented, isPresented in
                // Appearing closed leaves the host alone: another card may be showing in it.
                if wasPresented || isPresented { presentInHost() }
            }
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
    private func presentInHost() {
        guard !isUsingCover, let host else { return }
        host.content = isPresented
            ? AnyView(card().environment(\.glossary, glossary).environment(\.cardArt, cardArt)
                .environment(\.artPictureLoader, artLoader))
            : nil
    }

    /// The host outlives the page, which may be left (by a menu's Back) while its card is open. A cover closes itself.
    private func closeInHost() {
        guard !isUsingCover, isPresented else { return }
        isPresented = false
        host?.content = nil
    }
}
