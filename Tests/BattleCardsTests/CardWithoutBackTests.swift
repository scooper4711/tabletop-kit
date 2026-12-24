import CoreGraphics
import SwiftUI
import Testing
@testable import BattleCards

/// A creature without art has no back to turn to (tabletop-kit#36).
@Suite("Cards that get or lose their back")
@MainActor
struct CardWithoutBackTests {
    @Test("Turned over, a card shows its back while it has one, and its front once it has none",
          arguments: [true, false])
    func showsTheFrontWithoutABack(hasBack: Bool) throws {
        let faces = CardFaces(front: Color.white, back: Color.black, hasBack: hasBack, isFlipped: .constant(true),
                              fullScreenAction: .open {})
        let brightness = try #require(centerBrightness(of: faces))
        #expect(hasBack ? brightness < 0.1 : brightness > 0.9)
    }

    @Test("Only a card with a back has the flip icon", arguments: [true, false])
    func flipIcon(hasBack: Bool) throws {
        let bare = try #require(flipCorner(hasBack: hasBack, showsIcons: false))
        let withIcons = try #require(flipCorner(hasBack: hasBack, showsIcons: true))
        #expect((bare != withIcons) == hasBack)
    }

    @Test("A turned-over card that loses its back stays on its front when the back returns")
    func staysOnTheFront() async throws {
        let model = CardBackModel()
        model.isFlipped = true
        let window = try await showInWindow(TurnedCard(model: model))
        #expect(model.isFlipped)
        model.hasBack = false
        try await Task.sleep(for: .milliseconds(300))
        #expect(!model.isFlipped)
        model.hasBack = true
        try await Task.sleep(for: .milliseconds(300))
        #expect(!model.isFlipped)
        #expect(window.contentView != nil)
    }

    @Test("A card open in a window's host is drawn again when it loses its back, and not once it is closed")
    func hostDrawsAgain() async throws {
        let model = CardBackModel()
        let host = CardFullScreenHost()
        let window = try await showInWindow(OpeningPage(model: model).environment(\.cardFullScreenHost, host))
        model.isOpen = true
        try await Task.sleep(for: .milliseconds(300))
        #expect(model.drawings == [true])
        model.hasBack = false
        try await Task.sleep(for: .milliseconds(300))
        #expect(model.drawings == [true, false] && host.content != nil)
        model.isOpen = false
        try await Task.sleep(for: .milliseconds(300))
        model.hasBack = true
        try await Task.sleep(for: .milliseconds(300))
        #expect(host.content == nil)
        #expect(window.contentView != nil)
    }

    /// The card's image, small enough to compare.
    private func image(of view: some View) -> CGImage? {
        ImageRenderer(content: view.frame(width: 100, height: 140)).cgImage
    }

    private func centerBrightness(of view: some View) -> Double? {
        guard let image = image(of: view), let center = image.cropping(to: CGRect(x: 50, y: 70, width: 1, height: 1))
        else { return nil }
        return gray(center).first.map { Double($0) / 255 }
    }

    private func flipCorner(hasBack: Bool, showsIcons: Bool) -> [UInt8]? {
        let faces = CardFaces(front: Color.white, back: Color.black, hasBack: hasBack, isFlipped: .constant(false),
                              fullScreenAction: .open {}, controls: CardControls(showsIcons: showsIcons))
        return image(of: faces)?.cropping(to: CGRect(x: 40, y: 0, width: 60, height: 60)).map(gray)
    }

    private func gray(_ image: CGImage) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height)
        pixels.withUnsafeMutableBytes { buffer in
            CGContext(data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                      bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)?
                .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return pixels
    }
}

@MainActor @Observable
private final class CardBackModel {
    var hasBack = true
    var isFlipped = false
    var isOpen = false
    /// The `hasBack` that the page gave the card, each time a host drew it.
    @ObservationIgnored var drawings: [Bool] = []

    func draw(hasBack: Bool) -> Color {
        drawings.append(hasBack)
        return .white
    }
}

private struct TurnedCard: View {
    @Bindable var model: CardBackModel

    var body: some View {
        CardFaces(front: Color.white, back: Color.black, hasBack: model.hasBack, isFlipped: $model.isFlipped,
                  fullScreenAction: .open {})
    }
}

private struct OpeningPage: View {
    @Bindable var model: CardBackModel

    var body: some View {
        // Read here, so that a host drawing an outdated card would record the outdated value.
        let hasBack = model.hasBack
        Color.white.battleCardFullScreen(isPresented: $model.isOpen, hasBack: hasBack) {
            model.draw(hasBack: hasBack)
        } back: {
            Color.black
        }
    }
}
