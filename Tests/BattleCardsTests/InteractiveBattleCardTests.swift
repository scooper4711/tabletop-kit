import Bestiary
import CoreGraphics
import SwiftUI
import Testing
@testable import BattleCards

@Suite("Interactive cards")
@MainActor
struct InteractiveBattleCardTests {
    let size = CGSize(width: 300, height: 400)

    func render(_ view: some View) -> CGImage? {
        ImageRenderer(content: view.frame(width: size.width, height: size.height)).cgImage
    }

    @Test("Corners are the right fifth at the top and bottom", arguments: [
        (CGPoint(x: 290, y: 10), CardCorner?.some(.topTrailing)), (CGPoint(x: 240, y: 80), .topTrailing),
        (CGPoint(x: 295, y: 390), .bottomTrailing), (CGPoint(x: 240, y: 320), .bottomTrailing),
        (CGPoint(x: 239, y: 10), nil), (CGPoint(x: 290, y: 200), nil), (CGPoint(x: 10, y: 390), nil)
    ])
    func corners(location: CGPoint, corner: CardCorner?) {
        #expect(CardCorner(at: location, in: size) == corner)
    }

    @Test("Before the card is laid out, nothing is a corner")
    func noSize() {
        #expect(CardCorner(at: .zero, in: .zero) == nil)
    }

    @Test("A tap shows every icon; the pointer shows the icon of its corner")
    func controls() {
        var controls = CardControls(size: size)
        #expect(!controls.isShowing(.topTrailing))
        controls.hover(at: CGPoint(x: 290, y: 390))
        #expect(controls.isShowing(.bottomTrailing) && !controls.isShowing(.topTrailing))
        controls.hover(at: nil)
        #expect(!controls.isShowing(.bottomTrailing))
        controls.showsIcons = true
        #expect(controls.isShowing(.topTrailing) && controls.isShowing(.bottomTrailing))
    }

    @Test("A pinch past 1.2 opens full screen, under 0.8 closes it")
    func pinches() {
        #expect(CardPinch.opens(1.3) && !CardPinch.opens(1.2))
        #expect(CardPinch.closes(0.7) && !CardPinch.closes(0.8))
    }

    @Test("Full screen scales the card to the largest card that fits, whatever the window's shape")
    func fullScreenKeepsTheCardsProportions() {
        let card = FullScreenFit.layoutSize
        #expect(abs(card.width / card.height - 0.7) < 0.001)
        // A wide window: the height limits the card, and its text grows with it.
        #expect(FullScreenFit.scale(toFit: CGSize(width: 1800, height: card.height * 2), maximum: .infinity) == 2)
        // A tall, narrow one: the width does.
        #expect(FullScreenFit.scale(toFit: CGSize(width: card.width * 1.5, height: 3000), maximum: .infinity) == 1.5)
        #expect(FullScreenFit.scale(toFit: .zero) == 1)
    }

    @Test("Full screen grows a card no further than the limit, which on the Mac is 1.3")
    func fullScreenCapsTheScale() {
        let card = FullScreenFit.layoutSize
        let window = CGSize(width: card.width * 3, height: card.height * 2)
        #expect(FullScreenFit.scale(toFit: window, maximum: 1.3) == 1.3)
        // A space smaller than the limit still decides.
        #expect(FullScreenFit.scale(toFit: CGSize(width: card.width, height: card.height * 2), maximum: 1.3) == 1)
        #if os(macOS)
        #expect(FullScreenFit.scale(toFit: window) == 1.3)
        #else
        #expect(FullScreenFit.scale(toFit: window) == 2)
        #endif
    }

    @Test("The full-screen icon opens or closes")
    func fullScreenActions() {
        var opened = false
        var closed = false
        let open = FullScreenAction.open { opened = true }
        let close = FullScreenAction.close { closed = true }
        open.perform()
        close.perform()
        #expect(opened && closed)
        #expect(open.systemImage == "arrow.up.left.and.arrow.down.right")
        #expect(close.systemImage == "arrow.down.right.and.arrow.up.left")
        #expect(close.label == "Exit Full Screen")
    }

    @Test("Cards with and without a back draw, inside a host and outside one")
    func draws() {
        let creature = Creature(key: "test.ogre", name: "Test Ogre", game: .pathfinder)
        let flippable = InteractiveBattleCard {
            BattleCard(creature: creature, scrolls: false)
        } back: {
            CardBack(name: creature.name, game: .pathfinder, traits: []) { ArtPicture(path: "ogre") }
        }
        let frontOnly = InteractiveBattleCard { BattleCard(creature: creature, scrolls: false) }
        #expect(render(flippable) != nil)
        #expect(render(frontOnly.battleCardFullScreenHost()) != nil)
    }

    @Test("Faces draw with their icons for each action")
    func faces() {
        for action in [FullScreenAction.open {}, .close {}] {
            let faces = CardFaces(front: Color.white, back: Color.black, hasBack: true,
                                  isFlipped: .constant(true), fullScreenAction: action,
                                  controls: CardControls(showsIcons: true))
            #expect(render(faces) != nil)
        }
    }

    @Test("Full screen fills the host's window, or covers the screen without a host")
    func fullScreen() async throws {
        let card = InteractiveBattleCard(front: Color.white, back: Color.black, hasBack: true, isFullScreen: true)
        let hosted = try await showInWindow(card.battleCardFullScreenHost())
        #expect(hosted.contentView != nil)
        let covered = try await showInWindow(card)
        #expect(covered.contentView != nil)
        var closed = false
        let faces = FullScreenCard(front: Color.white, back: Color.black, hasBack: false,
                                   isFlipped: .constant(false)) { closed = true }
        #expect(render(faces) != nil)
        #expect(!closed)
    }

    @Test("A page without a card opens one in its host, and closes it there")
    func opensFromPage() async throws {
        let model = CardPageModel()
        let host = CardFullScreenHost()
        let window = try await showInWindow(CardPage(model: model).environment(\.cardFullScreenHost, host))
        #expect(host.content == nil)
        model.isOpen = true
        try await Task.sleep(for: .milliseconds(300))
        #expect(host.content != nil)
        #expect(window.contentView != nil)
        model.isOpen = false
        try await Task.sleep(for: .milliseconds(300))
        #expect(host.content == nil)
    }

    // The sheet doesn't attach in a test process, so this can't see the card.
    @Test("Opening and closing without a host doesn't crash")
    func opensWithoutHost() async throws {
        let model = CardPageModel()
        let window = try await showInWindow(CardPage(model: model))
        model.isOpen = true
        try await Task.sleep(for: .milliseconds(300))
        model.isOpen = false
        try await Task.sleep(for: .milliseconds(300))
        #expect(window.contentView != nil)
    }

    @Test("A page that replaces one with an open card keeps its own open", arguments: [true, false])
    func replacingPageKeepsItsCard(sharesFlag: Bool) async throws {
        let model = CardSwapModel(sharesFlag: sharesFlag)
        let host = CardFullScreenHost()
        let window = try await showInWindow(CardSwap(model: model).environment(\.cardFullScreenHost, host))
        #expect(host.content != nil)
        model.showsSecond = true
        try await Task.sleep(for: .milliseconds(300))
        #expect(host.content != nil && model.isSecondOpen)
        model.isSecondOpen = false
        try await Task.sleep(for: .milliseconds(300))
        #expect(host.content == nil)
        #expect(window.contentView != nil)
    }

    @Test("A card re-created while it is open closes")
    func recreatedCardCloses() async throws {
        let model = CardTurnModel()
        let host = CardFullScreenHost()
        let window = try await showInWindow(CardTurns(model: model).environment(\.cardFullScreenHost, host))
        #expect(host.content != nil)
        model.turn = 2
        try await Task.sleep(for: .milliseconds(300))
        #expect(host.content == nil)
        #expect(window.contentView != nil)
    }

    @Test("A page that is left closes its card, and one that appears leaves another's open")
    func leavingPageClosesCard() async throws {
        let model = CardPageModel()
        let host = CardFullScreenHost()
        host.present(Color.white, for: UUID())
        let window = try await showInWindow(CardPage(model: model).environment(\.cardFullScreenHost, host))
        #expect(host.content != nil)
        model.isOpen = true
        try await Task.sleep(for: .milliseconds(300))
        model.isShown = false
        try await Task.sleep(for: .milliseconds(300))
        #expect(host.content == nil && !model.isOpen)
        #expect(window.contentView != nil)
    }

    @Test("Art loads from the app's loader once the picture is on screen")
    func loadsArt() async throws {
        let picture = ArtPicture(path: "ogre")
            .environment(\.artPictureLoader, ArtPictureLoader { $0 == "ogre" ? squareImage(side: 4) : nil })
        let window = try await showInWindow(picture)
        #expect(window.contentView != nil)
        let missing = try await showInWindow(ArtPicture(path: "missing"))
        #expect(missing.contentView != nil)
    }

    @Test("Without a loader there's no art")
    func noLoader() async {
        #expect(await ArtPictureLoader.none.load("anything") == nil)
        let loader = ArtPictureLoader { $0 == "ogre" ? squareImage(side: 4) : nil }
        #expect(await loader.load("ogre") != nil)
    }
}

@MainActor @Observable
private final class CardPageModel {
    var isOpen = false
    var isShown = true
}

private struct CardPage: View {
    @Bindable var model: CardPageModel

    var body: some View {
        if model.isShown {
            Color.white.battleCardFullScreen(isPresented: $model.isOpen) { Color.red } back: { Color.blue }
        }
    }
}

@MainActor @Observable
private final class CardSwapModel {
    let sharesFlag: Bool
    var showsSecond = false
    var isFirstOpen = true
    private var isOwnOpen = true

    init(sharesFlag: Bool) {
        self.sharesFlag = sharesFlag
    }

    var isSecondOpen: Bool {
        get { sharesFlag ? isFirstOpen : isOwnOpen }
        set { if sharesFlag { isFirstOpen = newValue } else { isOwnOpen = newValue } }
    }
}

/// Two pages, each with a card that is open when the page appears.
private struct CardSwap: View {
    @Bindable var model: CardSwapModel

    var body: some View {
        if model.showsSecond {
            Color.white.battleCardFullScreen(isPresented: $model.isSecondOpen) { Color.red } back: { Color.blue }
        } else {
            Color.black.battleCardFullScreen(isPresented: $model.isFirstOpen) { Color.red } back: { Color.blue }
        }
    }
}

@MainActor @Observable
private final class CardTurnModel {
    var turn = 1
}

/// A card per turn, as in Turnkeeper's card panel. Only the first turn's starts full screen.
private struct CardTurns: View {
    let model: CardTurnModel

    var body: some View {
        InteractiveBattleCard(front: Color.white, back: Color.black, hasBack: true, isFullScreen: model.turn == 1)
            .id(model.turn)
    }
}
