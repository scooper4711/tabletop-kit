#if os(macOS)
import AppKit
import Bestiary
import SwiftUI
import Testing
@testable import CreatureIcons

@Suite("The creature icons")
struct CreatureIconTests {
    @Test("Every family has a drawing, 64 points square, with sharper copies for 2x and 3x",
          arguments: CreatureFamily.allCases)
    func drawing(family: CreatureFamily) throws {
        let image = try #require(CreatureIcon.bundle?.image(forResource: CreatureIcon.resourceName(family)))
        #expect(image.size == CGSize(width: 64, height: 64))
        #expect(image.representations.map(\.pixelsHigh).max() == 192)
        #expect(CreatureIcon.image(for: family) != nil)
    }

    /// A drawing that kept its background would be a full square of ink.
    @Test("A drawing is black on transparent, without a background", arguments: CreatureFamily.allCases)
    func template(family: CreatureFamily) throws {
        let image = try #require(CreatureIcon.bundle?.image(forResource: CreatureIcon.resourceName(family)))
        let bitmap = try #require(image.representations.compactMap { $0 as? NSBitmapImageRep }.first)
        var inked = 0, looked = 0
        for row in stride(from: 0, to: bitmap.pixelsHigh, by: 2) {
            for column in stride(from: 0, to: bitmap.pixelsWide, by: 2) {
                let color = try #require(bitmap.colorAt(x: column, y: row))
                looked += 1
                guard color.alphaComponent > 0.5 else { continue }
                inked += 1
                #expect(max(color.redComponent, color.greenComponent, color.blueComponent) < 0.1)
            }
        }
        #expect(inked * 10 > looked && inked * 10 < looked * 8)
    }

    @Test("A creature without a family gets the beast's paw")
    func withoutFamily() {
        #expect(CreatureIcon.image(for: nil) == CreatureIcon.image(for: .beast))
        #expect(CreatureIcon.image(for: nil) != CreatureIcon.image(for: .dragon))
    }

    @Test("A missing drawing gives the broader family's, and only then the paw")
    func fallsBack() {
        let drawings: [CreatureFamily: String] = [.troll: "troll", .humanoid: "hood", .beast: "paw"]
        #expect(CreatureIcon.drawing(for: .troll, in: drawings) == "troll")
        #expect(CreatureIcon.drawing(for: .orc, in: drawings) == "hood")
        #expect(CreatureIcon.drawing(for: .zombie, in: drawings) == "paw")
        #expect(CreatureIcon.drawing(for: .dragon, in: drawings) == "paw")
        #expect(CreatureIcon.drawing(for: .troll, in: [CreatureFamily: String]()) == nil)
    }

    @Test("No two families share a drawing")
    func distinct() throws {
        let drawings: [Data] = try CreatureFamily.allCases.map { family in
            let name = CreatureIcon.resourceName(family)
            return try #require(CreatureIcon.bundle?.image(forResource: name)?.tiffRepresentation)
        }
        #expect(Set(drawings).count == drawings.count)
    }

    @Test("The credit names the authors, the source, the license and the change")
    func credit() {
        let authors = "Caro Asercion, Cathelineau, Delapouite, Lorc and Skoll"
        for part in ["game-icons.net", authors, "CC BY 3.0", "Changed"] {
            #expect(CreatureIcon.credit.contains(part))
        }
    }
}
#endif
