#if os(macOS)
import AppKit
import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

@MainActor
@Suite("The components")
struct SkinComponentTests {
    /// Draws a view at its size and gives its pixels, in sRGB whatever the Mac's display is in.
    func draw(_ view: some View, size: CGSize) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        return try pixels(of: try #require(renderer.cgImage))
    }

    /// Draws a view as a window shows it, where a form lays out its sections, and gives its pixels in sRGB.
    func display(_ view: some View, size: CGSize) throws -> NSBitmapImageRep {
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        let picture = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: picture)
        return try pixels(of: try #require(picture.cgImage))
    }

    private func pixels(of image: CGImage) throws -> NSBitmapImageRep {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(data: nil, width: image.width, height: image.height,
                                             bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return NSBitmapImageRep(cgImage: try #require(context.makeImage()))
    }

    /// The color at a point of a picture. Points are parts of the picture.
    func color(in picture: NSBitmapImageRep, at point: CGPoint = CGPoint(x: 0.5, y: 0.5)) throws -> HexColor {
        let pixel = try #require(picture.colorAt(x: Int(CGFloat(picture.pixelsWide) * point.x),
                                                 y: Int(CGFloat(picture.pixelsHigh) * point.y)))
        return HexColor([pixel.redComponent, pixel.greenComponent, pixel.blueComponent].reduce(0) { value, part in
            value << 8 | UInt32((part * 255).rounded())
        })
    }

    /// How a color differs from one in a picture, in the worst channel, from 0 to 1.
    func difference(_ picture: NSBitmapImageRep, at point: CGPoint = CGPoint(x: 0.5, y: 0.5),
                    from color: HexColor) throws -> Double {
        let found = try self.color(in: picture, at: point)
        return zip(found.components, color.components).map { abs($0 - $1) }.max() ?? 1
    }

    /// The same for a view, drawn at a size.
    func difference(_ view: some View, size: CGSize? = nil, at point: CGPoint = CGPoint(x: 0.5, y: 0.5),
                    from color: HexColor) throws -> Double {
        try difference(draw(view, size: size ?? box), at: point, from: color)
    }

    func measure(_ view: some View) -> CGSize {
        NSHostingView(rootView: view.fixedSize()).fittingSize
    }

    func withSkins(_ body: (Skin) throws -> Void) throws {
        let files = try TestArt()
        defer { files.remove() }
        let art = SkinArt(folder: files.folder)
        for table in SkinRuleTests.tables { try body(Skin(table: table, art: art)) }
    }

    let box = CGSize(width: 80, height: 40)

    @Test("With no face a component draws exactly the app's own drawing")
    func flat() throws {
        let view = Color.clear.skinPanel { $0.background(HexColor(0x3366CC).color) }
        #expect(try difference(view, from: 0x3366CC) < 0.03)
        let background = SkinBackground { HexColor(0x3366CC).color }
        #expect(try difference(background, from: 0x3366CC) < 0.03)
    }

    @Test("Painted, a tint of mid gray is the color, and the flat drawing isn't there")
    func painted() throws {
        try withSkins { (skin: Skin) throws in
            let view = Color.clear.skinFace(.buttonTinted, tint: .color(0x2EA043)) { _ in Color.white }
            #expect(try difference(view.environment(\.skin, skin), from: 0x2EA043) < 0.03)
        }
    }

    @Test("Two skins at once, each on its own part of a screen, from one set of art")
    func subtrees() throws {
        let files = try TestArt()
        defer { files.remove() }
        let art = SkinArt(folder: files.folder)
        let part = Color.clear.skinFace(.buttonPrimary) { _ in HexColor(0xFF00FF).color }
        let view = HStack(spacing: 0) {
            part.environment(\.skin, Skin(table: .parchment, art: art))
            part.environment(\.skin, Skin(table: .starship, art: art))
            part
        }
        let picture = try draw(view, size: CGSize(width: 240, height: 40))
        for (place, color) in [(0.17, 0x1F76A0), (0.5, 0x28B0D6), (0.83, 0xFF00FF)] as [(CGFloat, HexColor)] {
            #expect(try difference(picture, at: CGPoint(x: place, y: 0.5), from: color) < 0.03)
        }
    }

    @Test("A panel 2,000 points tall is painted from end to end")
    func tallPanel() throws {
        try withSkins { (skin: Skin) throws in
            let picture = try draw(Color.clear.skinPanel { _ in Color.white }.environment(\.skin, skin)
                .background(HexColor(0xFF00FF).color), size: CGSize(width: 300, height: 2000))
            for place in stride(from: 0.05, through: 0.95, by: 0.1) {
                #expect(try difference(picture, at: CGPoint(x: 0.5, y: place), from: 0xFF00FF) > 0.2)
            }
        }
    }

    @Test("Everything inside a face gets the color scheme and ink it needs, in light and dark",
          arguments: [ColorScheme.light, .dark])
    func inside(scheme: ColorScheme) throws {
        struct Probe: View {
            @Environment(\.colorScheme) var scheme
            @Environment(\.skinInk) var ink
            let found: (ColorScheme, SkinInk?) -> Void
            var body: some View {
                found(scheme, ink)
                return Color.clear
            }
        }
        try withSkins { (skin: Skin) throws in
            let face = try #require(skin.face(.panel))
            var seen: [(ColorScheme, SkinInk?)] = []
            _ = try draw(Probe { seen.append(($0, $1)) }.skinPanel { $0 }
                .environment(\.skin, skin).environment(\.colorScheme, scheme), size: box)
            #expect(!seen.isEmpty && seen.allSatisfy { $0.0 == face.colorScheme && $0.1 == face.ink })
        }
    }

    @Test("Each ink is drawn on a face, and the app's own style off it")
    func ink() throws {
        try withSkins { (skin: Skin) throws in
            let face = try #require(skin.face(.panel))
            for role in SkinInkRole.allCases {
                let mark = Rectangle().skinInk(role) { $0.foregroundStyle(HexColor(0xFF00FF).color) }
                #expect(try difference(mark, from: 0xFF00FF) < 0.03)
                let onFace = mark.skinPanel { $0 }.environment(\.skin, skin)
                #expect(try difference(onFace, from: face.ink[role]) < 0.03)
            }
            let backgroundInk = try #require(skin.face(.background)).ink.primary
            let bare = Rectangle().skinInk(on: .background).environment(\.skin, skin)
            #expect(try difference(bare, from: backgroundInk) < 0.03)
            #expect(try difference(Rectangle().foregroundStyle(HexColor(0xFF00FF).color)
                .skinInk(on: .background), from: 0xFF00FF) < 0.03)
        }
    }

    @Test("A pop-up or bordered button on a face has room for its ink: its fill isn't one of the inks")
    func systemControls() throws {
        // Only Parchment: the test art's solid squares fill Starship's panel with its edge's color.
        try withSkins { (skin: Skin) throws in
            guard skin.id == .parchment, let face = skin.face(.panel) else { return }
            let button = Button(action: {}, label: { Color.clear.frame(width: 60, height: 30) })
                .buttonStyle(.bordered).skinPanel { $0 }.environment(\.skin, skin)
            let picture = try display(button, size: box)
            for ink in face.ink.all { #expect(try difference(picture, from: ink) > 0.15) }
        }
    }

    @Test("No component changes a view's size")
    func sameSize() throws {
        let text = Text("Goblin Warrior").padding(8)
        let views: [(Skin) -> AnyView] = [
            { AnyView(text.skinBar { $0 }.environment(\.skin, $0)) },
            { AnyView(text.skinTitle { $0 }.environment(\.skin, $0)) },
            { AnyView(text.skinPanel { $0 }.environment(\.skin, $0)) },
            { AnyView(text.skinRow(.selected) { $0 }.environment(\.skin, $0)) },
            { AnyView(text.skinNumberBox { $0 }.environment(\.skin, $0)) },
            { AnyView(text.skinPortrait { $0 }.environment(\.skin, $0)) },
            { AnyView(text.skinListRow(.waiting) { $0 }.environment(\.skin, $0)) },
            { AnyView(text.skinChip(.color(0x7E46BE)) { $0 }.environment(\.skin, $0)) }
        ]
        try withSkins { (skin: Skin) throws in
            for view in views { #expect(measure(view(skin)) == measure(text)) }
        }
    }

    @Test("Painted buttons and menus measure what the system's do, at every control size",
          arguments: [ControlSize.mini, .small, .regular, .large])
    func buttonSizes(size: ControlSize) throws {
        let button = Button("Next") {}
        let menu = Menu("Fight") { Button("Undo") {} }
        try withSkins { (skin: Skin) throws in
            for role in [SkinButtonRole.plain, .primary, .tinted(0x2EA043)] {
                let painted = button.skinButton(role) { $0 }.environment(\.skin, skin)
                #expect(measure(painted.controlSize(size)) == measure(button.buttonStyle(.bordered).controlSize(size)))
            }
            let painted = menu.skinMenu(.plain) { $0 }.environment(\.skin, skin)
            #expect(measure(painted.controlSize(size))
                == measure(menu.menuStyle(.button).buttonStyle(.bordered).controlSize(size)))
        }
        #expect(measure(button.skinButton(.plain) { $0.buttonStyle(.plain) })
            == measure(button.buttonStyle(.plain)))
        #expect(measure(menu.skinMenu(.plain) { $0.menuStyle(.button) }) == measure(menu.menuStyle(.button)))
    }

    @Test("A button is painted in its color, and a disabled one has no plate")
    func buttonFace() throws {
        try withSkins { (skin: Skin) throws in
            let button = Button(action: {}, label: { Color.clear.frame(width: 60, height: 30) })
                .skinButton(.tinted(0x2EA043)) { $0 }.environment(\.skin, skin).background(.white)
            #expect(try difference(button, from: 0x2EA043) < 0.03)
            #expect(try difference(button.disabled(true), from: 0x2EA043) > 0.2)
        }
    }

    @Test("A painted toggle shows whether it is on, and measures what the system's does")
    func toggle() throws {
        try withSkins { (skin: Skin) throws in
            @MainActor func toggle(_ isOn: Bool) -> some View {
                Toggle(isOn: .constant(isOn)) { Color.clear.frame(width: 60, height: 30) }
                    .skinToggle { $0.toggleStyle(.button) }.environment(\.skin, skin)
            }
            let off = try #require(skin.face(.button)).ground
            let on = try #require(skin.face(.buttonPrimary)).ground
            #expect(try difference(toggle(false), from: off) < 0.03)
            #expect(try difference(toggle(true), from: on) < 0.03)
            #expect(measure(toggle(true)) == measure(toggle(true).environment(\.skin, .flat)))
        }
    }

    @Test("A painted button's shortcut presses that button, not the hidden one that sizes it")
    func shortcut() throws {
        try withSkins { (skin: Skin) throws in
            var presses = 0
            let view = Button("Next") { presses += 1 }.skinButton(.primary) { $0 }
                .keyboardShortcut("k", modifiers: .command).environment(\.skin, skin)
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: box), styleMask: .titled,
                                  backing: .buffered, defer: false)
            window.contentView = NSHostingView(rootView: view)
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
                                         windowNumber: window.windowNumber, context: nil, characters: "k",
                                         charactersIgnoringModifiers: "k", isARepeat: false, keyCode: 40)
            #expect(window.performKeyEquivalent(with: try #require(event)))
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            #expect(presses == 1)
        }
    }

    @Test("A gauge keeps the app's size, fills to its part and marks its marks")
    func gauge() throws {
        let files = try TestArt()
        defer { files.remove() }
        let skin = Skin(table: .starship, art: SkinArt(folder: files.folder))
        func gauge(_ look: SkinGaugeLook) -> some View {
            SkinGauge(value: 5, total: 10, look: look) { HexColor(0xFF00FF).color.frame(width: 80, height: 20) }
        }
        let calm = SkinGaugeLook(marks: [0.75])
        #expect(measure(gauge(calm).environment(\.skin, skin)) == measure(gauge(calm)))
        let size = CGSize(width: 80, height: 20)
        let quarter = CGPoint(x: 0.25, y: 0.5)
        let picture = try draw(gauge(calm).environment(\.skin, skin), size: size)
        #expect(try difference(picture, at: quarter, from: 0x3CC86E) < 0.03)
        #expect(try difference(picture, at: CGPoint(x: 0.65, y: 0.5), from: 0x808080) < 0.03)
        #expect(try difference(picture, at: CGPoint(x: 0.73, y: 0.5), from: 0xFFFFFF) < 0.15)
        let alarming = try draw(gauge(.init(isAlarming: true)).environment(\.skin, skin), size: size)
        #expect(try difference(alarming, at: quarter, from: 0xE6503C) < 0.03)
        #expect(try difference(gauge(calm), size: size, at: quarter, from: 0xFF00FF) < 0.03)
    }
}
#endif
