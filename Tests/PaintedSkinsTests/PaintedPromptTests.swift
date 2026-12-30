#if os(macOS)
import AppKit
import ArtPieces
import SwiftUI
import Testing
@testable import PaintedSkins

/// What a Mac's text field makes of a painted prompt: AppKit draws it as the field's placeholder, which drops
/// `Text.italic()` and the field's own font. Read from the field, as a picture of so few letters says little.
@MainActor
@Suite("A painted prompt on the Mac")
struct PaintedPromptTests {
    @Test("It is slanted, in the body's size and the well's quiet ink")
    func slants() throws {
        for table in SkinTable.painted {
            let skin = Skin(table: table.withAllGroups, art: .none)
            let placeholder = try placeholder(of: Text("Name").paintedPrompt(on: skin))
            #expect(isItalic(placeholder.font), "\(skin.id)")
            #expect(placeholder.font.pointSize == NSFont.preferredFont(forTextStyle: .body).pointSize, "\(skin.id)")
            let ink = try #require(PaintedInk.prompt(on: skin))
            #expect(placeholder.color == ink, "\(skin.id)")
        }
    }

    @Test("In a field with a font of its own it takes the one it is given")
    func takesFont() throws {
        let skin = Skin(table: SkinTable.parchment.withAllGroups, art: .none)
        let placeholder = try placeholder(of: Text("Name").paintedPrompt(on: skin, font: .title2), in: .title2)
        #expect(isItalic(placeholder.font))
        #expect(placeholder.font.pointSize == NSFont.preferredFont(forTextStyle: .title2).pointSize)
    }

    @Test("Off a painted page it is the app's own")
    func unpainted() throws {
        #expect(Text("Name").paintedPrompt(on: nil, font: .title2) == Text("Name"))
    }

    private func isItalic(_ font: NSFont) -> Bool {
        font.fontDescriptor.symbolicTraits.contains(.italic)
    }

    /// The font and the color of the placeholder an empty field shows.
    private func placeholder(of prompt: Text, in font: Font = .body) throws -> (font: NSFont, color: HexColor) {
        let hosting = NSHostingView(rootView: TextField("Name", text: .constant(""), prompt: prompt)
            .font(font).frame(width: 200, height: 40))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 40), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        defer { window.close() }
        hosting.layoutSubtreeIfNeeded()
        let field = try #require(textField(in: hosting), "No text field")
        let words = try #require(field.placeholderAttributedString, "No placeholder")
        let attributes = words.attributes(at: 0, effectiveRange: nil)
        let color = try #require((attributes[.foregroundColor] as? NSColor)?.usingColorSpace(.sRGB))
        let parts = [color.redComponent, color.greenComponent, color.blueComponent]
        return (try #require(attributes[.font] as? NSFont),
                HexColor(parts.reduce(0) { $0 << 8 | UInt32(($1 * 255).rounded()) }))
    }

    private func textField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField { return field }
        return view.subviews.lazy.compactMap { textField(in: $0) }.first
    }
}
#endif
