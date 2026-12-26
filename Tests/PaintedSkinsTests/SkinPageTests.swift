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

    @Test("A page under a clear bar has the background's color scheme, whatever the device's; a flat one the device's",
          arguments: [ColorScheme.light, .dark])
    func clearBarScheme(device: ColorScheme) throws {
        try components.withSkins { (skin: Skin) throws in
            let face = try #require(skin.face(.background))
            let seen = try look { $0.skinnedPage(bar: .clear).environment(\.skin, skin)
                .environment(\.colorScheme, device) }
            #expect(!seen.isEmpty && seen.allSatisfy { $0.scheme == face.colorScheme })
        }
        let flat = try look { $0.skinnedPage(bar: .clear).environment(\.colorScheme, device) }
        #expect(!flat.isEmpty && flat.allSatisfy { $0.scheme == device })
    }

    @Test("A clear bar's title reads on the background: light on a dark one, dark on a light one")
    func clearBarTitle() {
        func skin(ground: HexColor, ink: HexColor) -> Skin {
            let background = SkinFace([], ground: ground, ink: .only(ink))
            return Skin(table: SkinTable(id: .parchment, faces: [.background: background]), art: .none)
        }
        #expect(skin(ground: 0x101010, ink: 0xFFFFFF).clearBarScheme == .dark)
        #expect(skin(ground: 0xF4ECD8, ink: 0x101010).clearBarScheme == .light)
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

    @Test("Inside the system look, text levels, the tint, links and buttons have the colors they have off a face",
          arguments: [ColorScheme.light, .dark])
    func systemStyles(device: ColorScheme) throws {
        let offAFace = try styles(SystemStyles().environment(\.colorScheme, device))
        #expect(Set(offAFace).count >= 5)
        try components.withSkins { (skin: Skin) throws in
            let looked = SystemStyles().systemLook().skinPanel { $0 }.environment(\.skin, skin)
                .recordingDeviceColorScheme().environment(\.colorScheme, device)
            #expect(try styles(looked) == offAFace)
            let onTheFace = SystemStyles().skinPanel { $0 }.environment(\.skin, skin)
            #expect(try styles(onTheFace) != offAFace)
        }
    }

    /// The color each of the system's styles is drawn in, as a window shows them.
    func styles(_ view: some View) throws -> [HexColor] {
        let picture = try components.display(view, size: CGSize(width: CGFloat(SystemStyles.count) * 40, height: 40))
        return try (0..<SystemStyles.count).map { index in
            let middle = CGPoint(x: (CGFloat(index) + 0.5) / CGFloat(SystemStyles.count), y: 0.5)
            return try components.color(in: picture, at: middle)
        }
    }

    /// What a sheet may show in the system's own colors, each filling a cell, on the ground of its color scheme: the
    /// three levels of text, the tint, and a link and buttons whose color is their own.
    struct SystemStyles: View {
        static let count = 7
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            HStack(spacing: 0) {
                Rectangle()
                Rectangle().foregroundStyle(.secondary)
                Rectangle().foregroundStyle(.tertiary)
                Rectangle().foregroundStyle(.tint)
                Button(role: .destructive) {} label: { Rectangle() }.buttonStyle(.borderless)
                Button {} label: { Rectangle() }.buttonStyle(.link)
                Link(destination: URL(filePath: "/")) { Rectangle() }
            }
            .background(scheme == .dark ? Color.black : .white)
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
