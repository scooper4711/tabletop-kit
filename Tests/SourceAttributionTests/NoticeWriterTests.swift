import Foundation
@testable import SourceAttribution
import Testing

struct NoticeWriterTests {
    private let horror = "Mite from the Tome of Horrors Complete © 2011, Necromancer Games, Inc."
    private var catalog: SourceCatalog {
        get throws {
            var gap = CatalogEntry(title: "New Book")
            gap.game = "sf2e"
            var neither = quoted("Foundry Only", .none)
            neither.note = "Paizo–Foundry agreement"
            return try SourceCatalog(entries: [
                quoted("Monster Core", .orc), quoted("Tech Core", .orc),
                quoted("Bestiary", .ogl, includes: [horror]), quoted("Bestiary 2", .ogl, includes: [horror]),
                gap, neither
            ])
        }
    }

    @Test func orcSourcesAreListedInTheAttributionNoticeInOrder() throws {
        let files = try NoticeWriter.notices(for: tally("Tech Core", "Monster Core"), catalog: catalog)
        #expect(files.map(\.name) == ["ORC License.md"])
        let text = try #require(files.first?.text)
        #expect(text.hasPrefix("1. ORC NOTICE\n"))
        #expect(text.contains("""
            2. ATTRIBUTION NOTICE
            * Monster Core © 2024, Paizo Inc.; Author: Someone.
            * Tech Core © 2024, Paizo Inc.; Author: Someone.

            3. RESERVED MATERIAL
            """))
        #expect(!text.contains("static/licenses") && !text.contains("{{"))
    }

    @Test func oglSourcesFollowTheOglsOwnNoticeWithTheirIncludesOnce() throws {
        let files = try NoticeWriter.notices(for: tally("Bestiary 2", "Bestiary"), catalog: catalog)
        #expect(files.map(\.name) == ["Open Game License.md"])
        let text = try #require(files.first?.text)
        #expect(text.hasPrefix("OPEN GAME LICENSE Version 1.0a\n"))
        #expect(text.hasSuffix("""
            15. COPYRIGHT NOTICE
            * Open Game License v 1.0 Copyright 2000, Wizards of the Coast, Inc.
            * Bestiary © 2024, Paizo Inc.; Author: Someone.
            * Bestiary 2 © 2024, Paizo Inc.; Author: Someone.
            * \(horror)

            """))
    }

    @Test func sourcesUnderBothLicensesGetBothNotices() throws {
        let files = try NoticeWriter.notices(for: tally("Bestiary", "Monster Core"), catalog: catalog)
        #expect(files.map(\.name) == ["ORC License.md", "Open Game License.md"])
    }

    @Test func aBookPrintedUnderBothLicensesIsInBothNotices() throws {
        let printings = try SourceCatalog(entries: [quoted("Guns & Gears", .ogl), quoted("Guns & Gears", .orc)])
        let files = try NoticeWriter.notices(for: tally("Guns & Gears"), catalog: printings)
        #expect(files.map(\.name) == ["ORC License.md", "Open Game License.md"])
        for file in files { #expect(file.text.contains("* Guns & Gears © 2024, Paizo Inc.; Author: Someone.")) }
    }

    @Test func everySourceThatCantBeAttributedIsListedAtOnce() throws {
        let sources = tally("Monster Core", "Unknown Book", "New Book", "Foundry Only")
        #expect(throws: AttributionError.unattributedSources([
            .init(title: "Foundry Only",
                  reason: "covered by neither the ORC License nor the OGL (Paizo–Foundry agreement)"),
            .init(title: "New Book", reason: "the catalog lacks its license, year, publisher, credits"),
            .init(title: "Unknown Book", reason: "not in the catalog")
        ])) {
            try NoticeWriter.notices(for: sources, catalog: catalog)
        }
    }

    @Test func aCreditMayBeAsLongAsTheLimitAndNoLonger() throws {
        func notices(_ change: (inout CatalogEntry, String) -> Void, length: Int) throws -> [NoticeFile] {
            var book = quoted("Large Book", .ogl)
            change(&book, String(repeating: "x", count: length))
            return try NoticeWriter.notices(for: tally("Large Book"), catalog: SourceCatalog(entries: [book]))
        }
        let limit = NoticeWriter.longestCredit
        let tooLong = AttributionError.unattributedSources([
            .init(title: "Large Book", reason: "the catalog holds a credit of 2001 characters for it, more than 2000")
        ])
        let places: [(inout CatalogEntry, String) -> Void] = [{ $0.notice = $1 }, { $0.includes = [$1] }]
        for place in places {
            #expect(try notices(place, length: limit).count == 1)
            #expect(throws: tooLong) { try notices(place, length: limit + 1) }
        }
    }

    @Test func aFailedImportLeavesTheEarlierNotices() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let written = try NoticeWriter.write(for: tally("Monster Core"), catalog: catalog, to: folder)
        let earlier = try written.map { try Data(contentsOf: $0) }
        #expect(throws: AttributionError.self) {
            try NoticeWriter.write(for: tally("Bestiary", "Unknown Book"), catalog: catalog, to: folder)
        }
        #expect(try written.map { try Data(contentsOf: $0) } == earlier)
    }

    @Test func writingReplacesANoticeTheSourcesNoLongerNeed() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try NoticeWriter.write(for: tally("Bestiary"), catalog: catalog, to: folder)
        let written = try NoticeWriter.write(for: tally("Monster Core"), catalog: catalog, to: folder)
        #expect(written.map(\.lastPathComponent) == ["ORC License.md"])
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(names == ["ORC License.md"])
    }

    @Test func errorsDescribeTheOperationAndEveryProblem() {
        let error = AttributionError.unattributedSources([.init(title: "New Book", reason: "not in the catalog")])
        #expect(error.description.hasPrefix("Writing the attribution notices failed: 1 sources"))
        #expect(error.description.contains("\n  New Book: not in the catalog\n"))
        let incomplete = AttributionError.unattributedSources([.init(title: "New Book", reason: "lacks its year")])
        #expect(incomplete.description.hasSuffix("\n  New Book: lacks its year"))
        #expect(AttributionError.duplicateTitles(["A", "B"]).description.hasSuffix("twice: A; B"))
        #expect(AttributionError.unreadableCatalog("x.json", "bad").description
            == "Reading the source catalog x.json failed: bad")
        #expect(AttributionError.malformedTally(line: 3, "z").description.contains("line 3"))
    }

    @Test func anUnknownBooksErrorHoldsWhatToAddAndWhere() throws {
        let title = #"The "New" Book"#
        let text = AttributionError.unattributedSources([.init(title: title, reason: "not in the catalog")]).description
        #expect(text.contains("Sources/SourceAttribution/Resources/source-catalog.json"))
        let start = try #require(text.firstIndex(of: "{"))
        let entry = try JSONDecoder().decode([String: String].self, from: Data(text[start...].utf8))
        #expect(entry["title"] == title)
    }
}

struct CollectionTests {
    private func blog() -> CatalogEntry {
        var blog = CatalogEntry(title: "Pathfinder Blog")
        blog.license = .orc
        blog.includes = ["Redpitch Alchemy © 2020, Paizo Inc.; Author: Ron Lundeen.",
                         "Apex of Power © 2023, Paizo Inc."]
        return blog
    }

    @Test func aCollectionNeedsOnlyALicense() {
        #expect(blog().isCollection && blog().missingFacts.isEmpty)
        var unlicensed = blog()
        unlicensed.license = nil
        #expect(unlicensed.missingFacts == ["license"])
    }

    @Test func aCollectionIsAttributedByItsPartsAlone() throws {
        let catalog = try SourceCatalog(entries: [blog(), quoted("Monster Core", .orc)])
        let files = try NoticeWriter.notices(for: tally("Pathfinder Blog", "Monster Core"), catalog: catalog)
        let text = try #require(files.first?.text)
        #expect(text.contains("""
            * Monster Core © 2024, Paizo Inc.; Author: Someone.
            * Apex of Power © 2023, Paizo Inc.
            * Redpitch Alchemy © 2020, Paizo Inc.; Author: Ron Lundeen.
            """))
        #expect(!text.contains("Pathfinder Blog"))
    }

    @Test func aBookThatIsAlsoInACollectionIsCreditedOnce() throws {
        let book = quoted("Origin", .ogl)
        let own = try #require(book.notice)
        let lookalike = "Origin © 2024, Paizo Inc.; Author: Someone"
        var year = CatalogEntry(title: "Season 1")
        year.license = .ogl
        year.includes = ["Escape © 2024, Paizo Inc.; Author: Someone.", lookalike, own]
        let catalog = try SourceCatalog(entries: [book, year])
        let files = try NoticeWriter.notices(for: tally("Origin", "Season 1"), catalog: catalog)
        let credits = try #require(files.first).credits
        #expect(credits.filter { $0 == own }.count == 1)
        #expect(credits.contains(lookalike) && credits.contains("Escape © 2024, Paizo Inc.; Author: Someone."))
        #expect(credits.count == 4, "the OGL's own notice and three credits")
    }

    @Test func theWholeCatalogIsCreditedOnceEachAndNothingIsLost() throws {
        let catalog = try SourceCatalog.bundled()
        let licensed = catalog.entries.filter { $0.missingFacts.isEmpty && [.orc, .ogl].contains($0.license) }
        var used = SourceTally()
        for entry in licensed { used.add(entry.title) }
        let expected = licensed.flatMap { ($0.isCollection ? [] : [$0.noticeLine]) + $0.includes }
        for file in try NoticeWriter.notices(for: used, catalog: catalog) {
            #expect(Set(file.credits).count == file.credits.count, "\(file.name) repeats a credit")
        }
        let credits = try NoticeWriter.notices(for: used, catalog: catalog).flatMap(\.credits)
        #expect(Set(credits).subtracting([NoticeWriter.oglOwnNotice]) == Set(expected))
    }

    @Test func aCollectionAloneStillCreditsEveryPart() throws {
        var year = CatalogEntry(title: "Season 1")
        year.license = .ogl
        year.includes = [try #require(quoted("Origin", .ogl).notice)]
        let catalog = try SourceCatalog(entries: [quoted("Origin", .ogl), year])
        let files = try NoticeWriter.notices(for: tally("Season 1"), catalog: catalog)
        #expect(files.first?.credits.dropFirst() == year.includes[...])
    }
}

private extension NoticeFile {
    /// The lines of its bulleted list.
    var credits: [String] {
        text.split(separator: "\n").filter { $0.hasPrefix("* ") }.map { String($0.dropFirst(2)) }
    }
}
