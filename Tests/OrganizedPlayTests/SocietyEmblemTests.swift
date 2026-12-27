#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import OrganizedPlay

@Suite("The Society emblems")
struct SocietyEmblemTests {
    @Test("Every campaign shows its own game's emblem")
    func campaigns() {
        #expect(SocietyEmblem(.pathfinder1) == .pathfinder)
        #expect(SocietyEmblem(.pathfinder2) == .pathfinder)
        #expect(SocietyEmblem(.starfinder1) == .starfinder)
        #expect(SocietyEmblem(.starfinder2) == .starfinder)
    }

    @Test("Each emblem is in the package, 80 points high, with sharper copies for 2x and 3x",
          arguments: SocietyEmblem.allCases)
    func resource(emblem: SocietyEmblem) throws {
        let image = try #require(SocietyEmblem.bundle?.image(forResource: emblem.resourceName))
        #expect(image.size.height == 80)
        let tallest = image.representations.map(\.pixelsHigh).max() ?? 0
        #expect(tallest == 240)
        #expect(emblem.image != nil)
    }

    @Test("The emblem is black on transparent, so a template takes the text's color", arguments: SocietyEmblem.allCases)
    func template(emblem: SocietyEmblem) throws {
        let image = try #require(SocietyEmblem.bundle?.image(forResource: emblem.resourceName))
        let bitmap = try #require(image.representations.compactMap { $0 as? NSBitmapImageRep }.first)
        var inked = 0
        for row in stride(from: 0, to: bitmap.pixelsHigh, by: 4) {
            for column in stride(from: 0, to: bitmap.pixelsWide, by: 4) {
                let color = try #require(bitmap.colorAt(x: column, y: row))
                guard color.alphaComponent > 0.5 else { continue }
                inked += 1
                #expect(max(color.redComponent, color.greenComponent, color.blueComponent) < 0.1)
            }
        }
        #expect(inked > 0)
    }

    @Test("The credit names both emblems and Paizo")
    func credit() {
        #expect(SocietyEmblem.credit.contains("Pathfinder Society and Starfinder Society emblems"))
        #expect(SocietyEmblem.credit.hasSuffix("trademarks of Paizo Inc."))
    }
}
#endif
