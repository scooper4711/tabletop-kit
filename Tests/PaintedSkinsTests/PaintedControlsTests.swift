import ArtPieces
import Testing
@testable import PaintedSkins

@Suite("The painted controls' rules")
struct PaintedControlRuleTests {
    @Test("A control in the accent takes the rows' type, or keeps its own")
    func accentFont() {
        #expect(PaintedAccentFont.rows.font == PaintedType.label)
        #expect(PaintedAccentFont.system.font == nil)
    }

    @Test("A prompt is the well's quiet ink, and none without a painted page or a well")
    func prompt() {
        for table in SkinTable.painted {
            let skin = Skin(table: table.withAllGroups, art: .none)
            #expect(PaintedInk.prompt(on: skin) == skin.face(.field)?.ink.secondary)
            #expect(PaintedInk.prompt(on: skin) != nil)
            #expect(PaintedInk.prompt(on: Skin(table: table, art: .none)) == nil)
        }
        #expect(PaintedInk.prompt(on: nil) == nil)
        #expect(PaintedInk.prompt(on: .flat) == nil)
    }

    @Test("A destructive button is on the palette's darker plate in its ink; the others on the skin's own")
    func buttons() {
        let palette = SkinPalette.starship
        #expect(PaintedButtonKind.plain.role(in: palette) == .plain)
        #expect(PaintedButtonKind.primary.role(in: palette) == .primary)
        #expect(PaintedButtonKind.destructive.role(in: palette) == .tinted(palette.destructivePlate))
        #expect(PaintedButtonKind.plain.ink(in: palette) == nil)
        #expect(PaintedButtonKind.primary.ink(in: palette) == nil)
        #expect(PaintedButtonKind.destructive.ink(in: palette) == palette.destructiveInk)
    }

    @Test("The rows' type steps up for a header and down for a chip")
    func type() {
        #expect(PaintedType.header != PaintedType.label)
        #expect(PaintedType.chip != PaintedType.label)
    }
}

#if os(macOS)
import SwiftUI

@MainActor
@Suite("The painted controls")
struct PaintedControlsTests {
    let components = SkinComponentTests()

    @Test("A label, a value and a control in the accent take the panel's inks on a painted page")
    func inks() throws {
        try withPageSkins { (skin: Skin) throws in
            let ink = try #require(skin.face(.panel)).ink
            #expect(try difference(Rectangle().paintedLabel(), on: skin, from: ink.accent) < 0.03)
            #expect(try difference(Rectangle().paintedValue(), on: skin, from: ink.primary) < 0.03)
            for font in PaintedAccentFont.allCases {
                let control = Rectangle().foregroundStyle(.tint).paintedAccent(font: font)
                #expect(try difference(control, on: skin, from: ink.accent) < 0.03)
            }
            let menu = Button {} label: { Rectangle() }.paintedMenu()
            #expect(try difference(menu, on: skin, from: ink.accent) < 0.03)
        }
    }

    @Test("A disabled destructive button and menu take the face's quiet ink, not the plate's or a faded accent")
    func disabledInks() throws {
        try withPageSkins { (skin: Skin) throws in
            let face = try #require(skin.face(.panel))
            let destructive = Button {} label: { Rectangle() }.paintedButton(.destructive).disabled(true)
            #expect(try difference(destructive, on: skin, from: face.ink.secondary) < 0.03, "\(skin.id)")
            let menu = Button {} label: { Rectangle() }.paintedMenu().disabled(true)
            #expect(try difference(menu, on: skin, from: face.ink.secondary) < 0.03, "\(skin.id)")
            #expect(Contrast.ratio(face.ink.secondary, face.ground) >= Contrast.readable, "\(skin.id)")
        }
    }

    @Test("Off a painted page the inks are the app's own")
    func unpainted() throws {
        try withPageSkins { (skin: Skin) throws in
            let label = Rectangle().foregroundStyle(HexColor(0xFF00FF).color).paintedLabel().skinPanel { $0 }
            #expect(try components.difference(label.environment(\.skin, skin), from: 0xFF00FF) < 0.03)
            let accent = Rectangle().foregroundStyle(.tint).paintedAccent().tint(HexColor(0xFF00FF).color)
                .skinPanel { $0 }
            #expect(try components.difference(accent.environment(\.skin, skin), from: 0xFF00FF) < 0.03)
        }
    }

    @Test("A field sits in the skin's well on a painted page, and as it is elsewhere")
    func field() throws {
        try withPageSkins { (skin: Skin) throws in
            let field = Color.clear.paintedField().background(HexColor(0xFF00FF).color)
            #expect(try components.difference(field.paintedPage().environment(\.skin, skin), from: 0xFF00FF) > 0.2)
            #expect(try components.difference(field.environment(\.skin, skin), from: 0xFF00FF) < 0.03)
        }
    }

    @Test("Every row, box, button and bar item draws, painted and Flat")
    func draws() throws {
        try withPageSkins { (skin: Skin) throws in
            let panel = rows(skin).skinPanel { $0 }
            _ = try components.draw(panel.paintedPage().environment(\.skin, skin), size: wide)
            _ = try components.draw(panel.environment(\.skin, skin), size: wide)
        }
        _ = try components.draw(rows(nil), size: wide)
    }

    let wide = CGSize(width: 320, height: 400)

    /// A view on a painted page's panel, as a section's face gives its rows their ink, and how it differs from a color.
    func difference(_ view: some View, on skin: Skin, from color: HexColor) throws -> Double {
        try components.difference(view.skinPanel { $0 }.paintedPage().environment(\.skin, skin), from: color)
    }

    func rows(_ skin: Skin?) -> some View {
        NavigationStack {
            VStack {
                PaintedLabeledValue("Player", value: "123456")
                PaintedLevelBox(level: 3)
                PaintedToggle("Shown", isOn: .constant(true))
                PaintedMenuTitle("Kind")
                MenuChevron()
                TextField("Name", text: .constant(""), prompt: Text("Name").paintedPrompt(on: skin))
                ForEach(PaintedButtonKind.allCases, id: \.self) { kind in
                    Button("Act") {}.paintedButton(kind)
                }
                Button("Remove", systemImage: "minus.circle") {}.paintedDanger()
            }
            .toolbar {
                PaintedBarItem(.cancellationAction) { Button("Cancel") {}.paintedButton() }
            }
        }
    }
}

#endif
