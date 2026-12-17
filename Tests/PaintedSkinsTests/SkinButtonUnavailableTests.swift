#if os(macOS)
import AppKit
import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

/// A disabled button's look (tabletop-kit#197): its title has to read at 4.5 to 1 on what it is drawn on.
@MainActor
@Suite("A disabled painted button")
struct SkinButtonUnavailableTests {
    nonisolated static let roles = [SkinButtonRole.plain, .primary, .tinted(0x2EA043)]
    /// Faces a button lies on, dark and light. Not the subject: the test art's solid square covers it, where
    /// Parchment's ring of stone is open.
    nonisolated static let grounds = [SkinSlot.panel, .section, .bar, .popover, .row, .bannerRow, .numberBox]

    let components = SkinComponentTests()
    let size = CGSize(width: 120, height: 60)

    @Test("Its ink reads at 4.5 to 1 on every face of a skin", arguments: SkinRuleTests.tables)
    func readableOnEveryFace(table: SkinTable) throws {
        for (slot, face) in table.withAllGroups.faces {
            var environment = EnvironmentValues()
            environment.skinInk = face.ink
            let ink = try #require(SkinUnavailableInk.ink(in: environment))
            #expect(Contrast.ratio(ink, face.ground) >= Contrast.readable, "\(table.id) \(slot.rawValue)")
        }
    }

    @Test("On no face its ink is the background's, and the system's secondary color in a skin without one")
    func offAFace() throws {
        var environment = EnvironmentValues()
        #expect(SkinUnavailableInk.ink(in: environment) == nil)
        #expect(SkinUnavailableInk().resolve(in: environment) == Color.secondary)
        for table in SkinRuleTests.tables {
            environment.skin = Skin(table: table, art: .none)
            let background = try #require(table.faces[.background])
            #expect(SkinUnavailableInk.ink(in: environment) == background.ink.secondary)
            #expect(SkinUnavailableInk().resolve(in: environment) == background.ink.secondary.color)
        }
    }

    @Test("Its title is drawn in the quiet ink of the face it lies on, readable there, in every skin and role",
          arguments: roles, grounds)
    func titleOnAFace(role: SkinButtonRole, ground: SkinSlot) throws {
        try withSkins { (skin: Skin) throws in
            let face = try #require(skin.face(ground))
            let title = try drawn(disabled(role, label: Rectangle()).padding(10).skinFace(ground) { $0 }, in: skin)
            #expect(distance(title, face.ink.secondary) < 0.03, "\(skin.id) \(title.value)")
            #expect(Contrast.ratio(title, face.ground) >= Contrast.readable, "\(skin.id) \(title.value)")
        }
    }

    @Test("On a painted page's background its title is drawn in the background's quiet ink", arguments: roles)
    func titleOnThePage(role: SkinButtonRole) throws {
        try withSkins { (skin: Skin) throws in
            let face = try #require(skin.face(.background))
            let title = try drawn(disabled(role, label: Rectangle()).background { SkinBackground { Color.clear } },
                                  in: skin)
            #expect(distance(title, face.ink.secondary) < 0.03, "\(skin.id) \(title.value)")
            #expect(Contrast.ratio(title, face.ground) >= Contrast.readable, "\(skin.id) \(title.value)")
        }
    }

    @Test("It has no plate, only an outline in its ink, heavier for a primary button", arguments: roles)
    func outline(role: SkinButtonRole) throws {
        try withSkins { (skin: Skin) throws in
            let ink = try #require(skin.face(.panel)).ink.secondary
            let empty = try drawn(Color.clear.skinPanel { $0 }, in: skin)
            let button = disabled(role, label: Color.clear).padding(10).skinPanel { $0 }.environment(\.skin, skin)
            let picture = try components.draw(button, size: size)
            #expect(try components.difference(picture, from: empty) < 0.03)
            #expect(try width(of: ink, in: picture) == (role == .primary ? 4 : 2))
        }
    }

    @Test("A disabled toggle still shows whether it is on, and a disabled button measures what it did")
    func toggleAndSize() throws {
        try withSkins { (skin: Skin) throws in
            let ink = try #require(skin.face(.panel)).ink.secondary
            let widths = try [true, false].map { isOn in
                let toggle = Toggle(isOn: .constant(isOn)) { Color.clear.frame(width: 60, height: 30) }
                    .skinToggle { $0 }.disabled(true).padding(10).skinPanel { $0 }.environment(\.skin, skin)
                return try width(of: ink, in: components.draw(toggle, size: size))
            }
            #expect(widths == [4, 2])
            let button = Button("Next") {}.skinButton(.primary) { $0 }.environment(\.skin, skin)
            #expect(components.measure(button.disabled(true)) == components.measure(button))
        }
    }

    private func disabled(_ role: SkinButtonRole, label: some View) -> some View {
        Button(action: {}, label: { label.frame(width: 60, height: 30) }).skinButton(role) { $0 }.disabled(true)
    }

    /// Each skin with every group, for the faces of the edges.
    private func withSkins(_ body: (Skin) throws -> Void) throws {
        try components.withSkins { (shared: Skin) throws in
            try body(Skin(table: shared.table.withAllGroups, art: shared.art))
        }
    }

    /// The color in the middle of a view, drawn in a skin.
    private func drawn(_ view: some View, in skin: Skin) throws -> HexColor {
        let picture = try components.draw(view.environment(\.skin, skin), size: size)
        let pixel = try #require(picture.colorAt(x: picture.pixelsWide / 2, y: picture.pixelsHigh / 2))
        return HexColor([pixel.redComponent, pixel.greenComponent, pixel.blueComponent].reduce(0) { value, part in
            value << 8 | UInt32((part * 255).rounded())
        })
    }

    private func distance(_ first: HexColor, _ second: HexColor) -> Double {
        zip(first.components, second.components).map { abs($0 - $1) }.max() ?? 1
    }

    /// How many pixels of a picture's middle row are a color.
    private func width(of color: HexColor, in picture: NSBitmapImageRep) throws -> Int {
        try (0..<picture.pixelsWide).count { column in
            let point = CGPoint(x: (CGFloat(column) + 0.5) / CGFloat(picture.pixelsWide), y: 0.5)
            return try components.difference(picture, at: point, from: color) < 0.03
        }
    }
}
#endif
