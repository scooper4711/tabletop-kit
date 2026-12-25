import Bestiary
import Foundation
import Testing
@testable import CreatureImport

@Suite("Embedded entries")
struct EmbedTests {
    @Test("An embed prints the entry's text, in paragraphs of its own")
    func printsTheText() throws {
        let repository = try EmbedRepository([
            .init("charm", "<p>A small charm.</p><h3>Benefit</h3><p>@Embed[\(link("ward")) inline]</p><p>The end.</p>"),
            .init("ward", "<p>You gain a ward.</p><p>It fades.</p>")
        ])
        #expect(try repository.convert("charm") == "A small charm.\nBenefit\nYou gain a ward.\nIt fades.\nThe end.")
    }

    @Test("Embeds nest, and the same entry can come twice")
    func nests() throws {
        let repository = try EmbedRepository([
            .init("belt", "<p>@Embed[\(link("feature")) inline]</p>"),
            .init("feature", "<p>Adept</p><p>@Embed[\(link("action")) inline=true]</p>"
                + "<p>Paragon</p><p>@Embed[\(link("action")) inline hr=false]</p>"),
            .init("action", "<p>You leap.</p>")
        ])
        var converter = try repository.converter()
        #expect(converter.convert(repository.text("belt")).markup == "Adept\nYou leap.\nParagon\nYou leap.")
        #expect(converter.leftOutEmbeds.isEmpty)
    }

    @Test("Formulas use the embedded entry's level, and the outer text's again after it")
    func levels() throws {
        let formula = "@Damage[(@item.level)d6[fire]]"
        let repository = try EmbedRepository([
            .init("outer", "<p>\(formula)</p><p>@Embed[\(link("inner")) inline]</p><p>\(formula)</p>"),
            .init("inner", "<p>\(formula)</p>", level: 3)
        ])
        var converter = try repository.converter()
        let markup = converter.convert(repository.text("outer"), values: .level(7)).markup
        let dice = markup.matches(of: /\{\{damage:(\d+)d6/).compactMap { String($0.output.1) }
        #expect(dice == ["7", "3", "7"], "\(markup)")
    }

    @Test("An entry that embeds itself, or two that embed each other, end and are reported", arguments: [
        ["a": "a"], ["a": "b", "b": "a"]
    ])
    func circles(embeds: [String: String]) throws {
        let repository = try EmbedRepository(embeds.map { name, target in
            .init(name, "<p>Text of \(name).</p><p>@Embed[\(link(target)) inline]</p>")
        })
        var converter = try repository.converter()
        let markup = converter.convert("@Embed[\(link("a")) inline]").markup
        #expect(markup == embeds.keys.sorted().map { "Text of \($0)." }.joined(separator: "\n"))
        #expect(converter.leftOutEmbeds == ["\(link("a")) (embeds itself)": 1])
    }

    @Test("An entry that isn't there leaves its label, and is reported")
    func notFound() throws {
        var converter = try EmbedRepository([]).converter()
        #expect(converter.convert("<p>See @Embed[\(link("gone")) inline]{the rule}.</p>").markup == "See the rule.")
        #expect(converter.convert("<p>@Embed[\(link("gone")) inline]</p>").markup.isEmpty)
        #expect(converter.leftOutEmbeds == ["\(link("gone")) (not found)": 2])
    }

    @Test("The label of a missing entry stays a line of its own")
    func notFoundAlone() throws {
        var converter = try EmbedRepository([]).converter()
        let html = "<p>Before.</p><p>@Embed[\(link("gone")) inline]{A label}</p><p>After.</p>"
        #expect(converter.convert(html).markup == "Before.\nA label\nAfter.")
    }

    @Test("The books of embedded entries are told once per text, nested ones too")
    func books() throws {
        let repository = try EmbedRepository([
            .init("item", "@Embed[\(link("feature")) inline]", book: "Book A"),
            .init("feature", "Text. @Embed[\(link("action")) inline]", book: "Book B"),
            .init("action", "More.", book: "Book C"), .init("nameless", "Text.", book: "")
        ])
        var converter = try repository.converter()
        _ = converter.convert(repository.text("item"))
        #expect(converter.takeEmbeddedBooks() == ["Book B", "Book C"])
        #expect(converter.takeEmbeddedBooks().isEmpty)
        _ = converter.convert("@Embed[\(link("nameless")) inline]")
        #expect(converter.takeEmbeddedBooks() == [""])
    }

    @Test("Without a repository an embed leaves its label, as before, and its text no links")
    func withoutARepository() throws {
        var plain = Fixtures.converter()
        #expect(plain.convert("<p>A @Embed[\(link("ward")) inline]{ward}.</p>").markup == "A ward.")
        #expect(plain.convert("<p>@Embed[\(link("ward")) inline]</p>").markup.isEmpty)
        #expect(plain.leftOutEmbeds.isEmpty && plain.takeEmbeddedBooks().isEmpty)
        #expect(plain.unparsedEnrichers == ["Embed", "Embed"])
        let repository = try EmbedRepository([.init("ward", "@UUID[\(link("ward"))]{A ward}")])
        #expect(try repository.convert("ward") == "A ward", "links stay plain text for an app without a glossary")
    }

    @Test("The bestiary's import counts a glossary entry under the books it embeds, and reports what it left out")
    func countsTheBooks() throws {
        let repository = try EmbedRepository([
            .init("item", "<p>@Embed[\(link("feature")) inline]</p><p>@Embed[\(link("gone")) inline]</p>",
                  book: "Book A"),
            .init("feature", "Text of the feature.", book: "Book B")
        ], linkedFrom: "item")
        let output = repository.folder.appendingPathComponent("Generated")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let report = try BestiaryImporter(configuration: ImportConfiguration(
            repository: repository.folder, outputDirectory: output, configurationDirectory: repository.folder)).run()
        #expect(report.sourceCounts == ["Book A": 1, "Book B": 1])
        #expect(report.leftOutEmbeds == ["\(link("gone")) (not found)": 1])
        #expect(report.markdown(creatures: []).contains("## Embedded entries left out\n\n- \(link("gone"))"))
    }

    @Test("A link inside an embedded text leads to a glossary entry")
    func linksInsideAnEmbed() throws {
        let repository = try EmbedRepository([
            .init("outer", "<p>@Embed[\(link("inner")) inline]</p>"),
            .init("inner", "<p>You can @UUID[\(link("target"))]{leap}.</p>"), .init("target", "<p>You leap.</p>")
        ], linkedFrom: "outer")
        let output = repository.folder.appendingPathComponent("Generated")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        _ = try BestiaryImporter(configuration: ImportConfiguration(
            repository: repository.folder, outputDirectory: output, configurationDirectory: repository.folder)).run()
        let bestiary = try BestiaryStore(generatedDirectory: output)
        let outer = try #require(bestiary.glossaryEntry("pf2e.test-items.outer"))
        #expect(outer.text.markup == "You can {{link:pf2e.test-items.target|leap}}.")
        #expect(bestiary.glossaryEntry("pf2e.test-items.target")?.text.markup == "You leap.")
    }

    @Test("A creature counts once under each book its texts embed")
    func countsACreaturesBooks() {
        var creature = Creature(key: "pf2e.pack.zombie", name: "Zombie", game: .pathfinder)
        creature.source.title = "Book A"
        var report = ImportReport()
        report.count(creature, from: .object([:]), embedding: ["Book A", "Book B"])
        #expect(report.sourceCounts == ["Book A": 1, "Book B": 1])
    }

    @Test("An embed's argument is a link and its options")
    func request() {
        let request = EmbedRequest(argument: "Compendium.pf2e.feats-srd.Item.abc inline  header=true")
        #expect(request.link == "Compendium.pf2e.feats-srd.Item.abc")
        #expect(request.options == ["inline", "header=true"])
        #expect(EmbedRequest(argument: "").link.isEmpty)
    }
}

/// The link to one of an `EmbedRepository`'s entries.
private func link(_ name: String) -> String { "Compendium.pf2e.test-items.Item.\(name)" }

/// A pf2e repository of its own in a temporary folder, with one pack of made-up entries. Each entry's ID is its name.
private final class EmbedRepository {
    struct Entry {
        let name: String
        let text: String
        let level: Int
        let book: String

        init(_ name: String, _ text: String, level: Int = 1, book: String = "A Book") {
            (self.name, self.text, self.level, self.book) = (name, text, level, book)
        }
    }

    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("EmbedTests-\(UUID())")
    private let entries: [Entry]

    /// - Parameter linkedFrom: An entry that a creature's glossary links to, for a whole import.
    init(_ entries: [Entry], linkedFrom linked: String? = nil) throws {
        self.entries = entries
        let pack = folder.appendingPathComponent("packs/pf2e/items")
        try FileManager.default.createDirectory(at: pack, withIntermediateDirectories: true)
        for name in ["static", "src", "system.sf2e.json"] {
            try FileManager.default.copyItem(at: Fixtures.repository().appendingPathComponent(name),
                                             to: folder.appendingPathComponent(name))
        }
        var packs = [["name": "test-items", "label": "Items", "type": "Item", "path": "packs/pf2e/items"]]
        for entry in entries {
            try write(["_id": entry.name, "name": entry.name, "type": "equipment", "system": [
                "description": ["value": entry.text], "level": ["value": entry.level],
                "publication": ["title": entry.book]
            ]], to: "packs/pf2e/items/\(entry.name).json")
        }
        if let linked {
            packs.append(["name": "test-conditions", "label": "Conditions", "type": "Item",
                          "path": "packs/pf2e/conditions"])
            let conditions = folder.appendingPathComponent("packs/pf2e/conditions")
            try FileManager.default.createDirectory(at: conditions, withIntermediateDirectories: true)
            try write(["_id": "c", "name": "Linking", "type": "condition", "system": [
                "description": ["value": "@UUID[\(link(linked))]"]
            ]], to: "packs/pf2e/conditions/linking.json")
        }
        try write(["packs": packs], to: "system.pf2e.json")
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    func text(_ name: String) -> String { entries.first { $0.name == name }?.text ?? "" }

    func converter() throws -> RulesTextConverter {
        try RulesTextConverter(localizer: Localizer(roots: []), embedsFrom: folder)
    }

    func convert(_ name: String) throws -> String {
        var converter = try converter()
        return converter.convert(text(name)).markup
    }

    private func write(_ json: [String: Any], to path: String) throws {
        try JSONSerialization.data(withJSONObject: json).write(to: folder.appendingPathComponent(path))
    }
}
