import ArtPieces
import Foundation
import Testing
@testable import PaintedSkins

@Suite("Skins as data")
struct SkinDataTests {
    /// The kit's tables with every group, as an app asking for all of them draws.
    static let everyGroup = SkinCatalog(tables: [SkinTable.parchment, .starship].map { table in
        SkinGroup.allCases.reduce(table) { $0.adding($1) }
    }, extraPieces: ["icon"], extraPiecesBySkin: [.parchment: ["parchment-icon"]])

    @Test("The kit's tables, every group included, come back as they were written")
    func roundTrip() throws {
        let data = try Self.everyGroup.encodedData()
        #expect(try SkinCatalog(data: data) == Self.everyGroup)
        #expect(try SkinCatalog(data: data).encodedData() == data)
    }

    @Test("The fixture comes back as it was written")
    func fixtureRoundTrip() throws {
        #expect(try SkinCatalog(data: SkinDataFixture.catalog.encodedData()) == SkinDataFixture.catalog)
    }

    @Test("The fixture's file is what the encoder writes, byte for byte")
    func golden() throws {
        let written = try SkinDataFixture.catalog.encodedData()
        let url = SkinDataFixture.fixture("skin-format.json")
        if ProcessInfo.processInfo.environment["UPDATE_SKIN_FIXTURES"] != nil { try written.write(to: url) }
        #expect(try Data(contentsOf: url) == written)
    }

    @Test("The fixture uses every kind, middle and shape")
    func coverage() {
        let catalog = SkinDataFixture.catalog
        let layers = SkinDataFixture.layers(of: catalog)
        #expect(Set(layers.map { PaintKind($0.paint) }) == Set(PaintKind.allCases))
        #expect(Set(SkinDataFixture.edges(of: catalog).map(EdgeKind.init)) == Set(EdgeKind.allCases))
        #expect(Set(SkinDataFixture.corners(of: catalog).map(CornersKind.init)) == Set(CornersKind.allCases))
        #expect(Set(layers.map(\.middle)) == Set(SkinLayer.Middle.allCases))
        let shapes = layers.map(\.cut) + SkinDataFixture.faces(of: catalog).map(\.shape)
        #expect(Set(shapes) == Set(SkinShape.allCases))
        #expect(layers.contains { !$0.tallest.isFinite } && layers.contains { $0.tallest.isFinite })
    }

    @Test("One face of the fixture sets every field to something other than its default")
    func everyFieldSet() throws {
        let face = SkinDataFixture.everyField
        let plain = SkinFace([], ground: 0, ink: .only(0))
        #expect(face.contentOffset != plain.contentOffset && face.isTextShadowed != plain.isTextShadowed)
        #expect(face.runsUnderSafeArea != plain.runsUnderSafeArea && face.shape != plain.shape)
        #expect(!face.front.isEmpty && !face.otherInks.isEmpty && face.wordsArea != nil)
        let layer = try #require(face.layers.first)
        let plainLayer = SkinLayer(.piece(""))
        #expect(layer.caps != plainLayer.caps && layer.tallest != plainLayer.tallest)
        #expect(layer.middle != plainLayer.middle)
        #expect(layer.reach != plainLayer.reach && layer.cut != plainLayer.cut && layer.shade != plainLayer.shade)
        let frame = try #require(face.frame)
        let plainFrame = SkinFrame(edge: .none, narrowEdge: .none)
        #expect(frame.inset != plainFrame.inset && frame.narrowInset != plainFrame.narrowInset)
        #expect(frame.reach != plainFrame.reach && frame.cornerSize != plainFrame.cornerSize)
    }

    @Test("Every stored property is a key: a field added to a type and forgotten in its coding fails here")
    func storedPropertiesAreKeys() throws {
        let face = SkinDataFixture.everyField
        try expectKeys(of: face)
        try expectKeys(of: try #require(face.layers.first))
        try expectKeys(of: try #require(face.frame))
        try expectKeys(of: face.ink)
    }

    @Test("Every field is written, none as null, with sorted keys")
    func written() throws {
        let text = try #require(String(data: SkinDataFixture.catalog.encodedData(), encoding: .utf8))
        #expect(text.contains("\"tallest\" : null") && text.contains("\"wordsArea\" : null"))
        #expect(text.contains("\"fixtureAppSlot\" : {") && text.contains("\"ground\" : \"#5A1312\""))
        #expect(text.hasPrefix("{\n  \"extraPieces\" : [\n    \"fixture-icon\"\n  ],"))
    }

    @Test("A format it doesn't know is refused")
    func unknownFormat() throws {
        let data = try edited { $0["format"] = 2 }
        #expect(throws: SkinDataError.unsupportedFormat(2)) { try SkinCatalog(data: data) }
    }

    @Test("A key it doesn't know is refused, with its path")
    func unknownKey() throws {
        let data = try edited { file in
            var skins = file["skins"] as? [String: Any]
            var parchment = skins?["parchment"] as? [String: Any]
            var faces = parchment?["faces"] as? [String: Any]
            var chip = faces?["chip"] as? [String: Any]
            chip?["glow"] = true
            faces?["chip"] = chip
            parchment?["faces"] = faces
            skins?["parchment"] = parchment
            file["skins"] = skins
        }
        #expect(throws: SkinDataError.unexpectedContent(at: "/skins/parchment/faces/chip/glow")) {
            try SkinCatalog(data: data)
        }
    }

    @Test("A kind it doesn't know is refused")
    func unknownKind() throws {
        let text = try #require(String(data: SkinDataFixture.catalog.encodedData(), encoding: .utf8))
        let data = Data(text.replacingOccurrences(of: "\"kind\" : \"mirrored\"", with: "\"kind\" : \"spun\"").utf8)
        #expect(throws: SkinDataError.unknownKind("spun", of: "corners")) { try SkinCatalog(data: data) }
    }

    @Test("Flat isn't a skin with faces, and colors are #RRGGBB")
    func invalidValues() throws {
        let flat = try edited { file in
            var skins = file["skins"] as? [String: Any]
            skins?["flat"] = ["faces": [String: Any]()]
            file["skins"] = skins
        }
        #expect(throws: SkinDataError.unknownSkin("flat")) { try SkinCatalog(data: flat) }
        let text = try #require(String(data: SkinDataFixture.catalog.encodedData(), encoding: .utf8))
        let lower = Data(text.replacingOccurrences(of: "#5A1312", with: "5A1312").utf8)
        #expect(throws: SkinDataError.invalidColor("5A1312")) { try SkinCatalog(data: lower) }
    }

    /// The keys a value is written with are its stored properties' names.
    private func expectKeys(of value: some Encodable) throws {
        let object = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
        #expect(Set(object.keys) == Set(Mirror(reflecting: value).children.compactMap(\.label)))
    }

    /// The fixture's file with a change made to its top level.
    private func edited(_ change: (inout [String: Any]) -> Void) throws -> Data {
        var file = try #require(try JSONSerialization.jsonObject(with: SkinDataFixture.catalog.encodedData())
            as? [String: Any])
        change(&file)
        return try JSONSerialization.data(withJSONObject: file)
    }
}
