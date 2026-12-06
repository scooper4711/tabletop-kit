#if os(macOS)
import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

@MainActor
@Suite("A page's helpers")
struct SkinPageTests {
    let components = SkinComponentTests()

    @Test("Quiet text is the face's secondary ink, and the app's own style off a face")
    func quiet() throws {
        try components.withSkins { (skin: Skin) throws in
            let face = try #require(skin.face(.panel))
            let onFace = Rectangle().quiet().skinPanel { $0 }.environment(\.skin, skin)
            #expect(try components.difference(onFace, from: face.ink.secondary) < 0.03)
        }
    }

    @Test("A painted page has the skin's background behind it, whatever its bar",
          arguments: [SkinPageBar.painted, .clear])
    func paintedPage(bar: SkinPageBar) throws {
        try components.withSkins { (skin: Skin) throws in
            let page = Color.clear.skinnedPage(bar: bar).environment(\.skin, skin).background(HexColor(0xFF00FF).color)
            #expect(try components.difference(page, from: 0xFF00FF) > 0.2)
        }
    }

    @Test("A flat page is left as it is")
    func flatPage() throws {
        let page = Color.clear.skinnedPage().background(HexColor(0xFF00FF).color)
        #expect(try components.difference(page, from: 0xFF00FF) < 0.03)
    }

    @Test("Inside the system look nothing of the face is left, and the device's color scheme is back",
          arguments: [ColorScheme.light, .dark])
    func systemLook(device: ColorScheme) throws {
        try components.withSkins { (skin: Skin) throws in
            let seen = try look { $0.systemLook().skinPanel { $0 }.environment(\.skin, skin)
                .recordingDeviceColorScheme().environment(\.colorScheme, device) }
            #expect(!seen.isEmpty)
            #expect(seen.allSatisfy { $0.skin == .flat && $0.ink == nil && $0.scheme == device })
        }
    }

    @Test("Without a recorded color scheme, the system look keeps the one it is in")
    func unrecorded() throws {
        try components.withSkins { (skin: Skin) throws in
            let face = try #require(skin.face(.panel))
            let seen = try look { $0.systemLook().skinPanel { $0 }.environment(\.skin, skin) }
            #expect(!seen.isEmpty && seen.allSatisfy { $0.skin == .flat && $0.scheme == face.colorScheme })
        }
    }

    @Test("Flat, the system look changes nothing")
    func flatLook() throws {
        let seen = try look { $0.systemLook().environment(\.colorScheme, .dark) }
        #expect(!seen.isEmpty && seen.allSatisfy { $0.skin == .flat && $0.scheme == .dark })
    }

    struct Seen {
        let skin: SkinID
        let ink: SkinInk?
        let scheme: ColorScheme
    }

    /// What a view inside sees, drawn in the wrapping the test gives it.
    func look(_ wrap: (Probe) -> some View) throws -> [Seen] {
        var seen: [Seen] = []
        _ = try components.draw(wrap(Probe { seen.append($0) }), size: components.box)
        return seen
    }

    struct Probe: View {
        @Environment(\.skin) var skin
        @Environment(\.skinInk) var ink
        @Environment(\.colorScheme) var scheme
        let found: (Seen) -> Void

        var body: some View {
            found(Seen(skin: skin.id, ink: ink, scheme: scheme))
            return Color.clear
        }
    }
}
#endif
