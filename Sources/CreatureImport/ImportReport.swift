import Bestiary
import Foundation

/// What the import found and what it couldn't handle, written to `Generated/import-report.md`.
public struct ImportReport: Sendable {
    public var creatureCount = 0
    /// Spells, items, conditions, traits and abilities the cards link to.
    public var glossaryCount = 0
    /// Names a player character's card can link by.
    public var glossaryNameCount = 0
    /// Title of a book, as the data spells it → how many creatures and glossary entries come from it, for the license
    /// notices. A creature whose own items name other books counts under each of them too: their text is on its card.
    public var sourceCounts: [String: Int] = [:]
    /// Creatures and glossary entries whose data names no book, such as the traits.
    public var unsourcedCount = 0
    /// Enricher name → how often it could not be converted.
    public var unparsedEnrichers: [String: Int] = [:]
    /// Link of an embed whose text was left out, with the reason → how often.
    public var leftOutEmbeds: [String: Int] = [:]

    public init() {}

    public func markdown(creatures: [Creature]) -> String {
        var lines = ["# Bestiary import report", ""]
        lines += packTable(creatures)
        lines += ["", "## Enrichers left as plain text", ""]
        lines += unparsedEnrichers.sorted { $0.key < $1.key }.map { "- @\($0.key): \($0.value)" }
        if !leftOutEmbeds.isEmpty {
            lines += ["", "## Embedded entries left out", ""]
            lines += leftOutEmbeds.sorted { $0.key < $1.key }.map { "- \($0.key): \($0.value)" }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Counts a creature under its book, and once under each other book its own items name or its texts embed.
    mutating func count(_ creature: Creature, from document: JSONValue, embedding books: Set<String> = []) {
        let titles = document["items"].array.map { $0[path: "system.publication.title"].string }
        count(source: creature.source.title, embedding: books.union(titles.filter { !$0.isEmpty }))
    }

    /// Counts one imported record under its book, and once under each other book whose entries its text embeds.
    mutating func count(source title: String, embedding books: Set<String>) {
        count(source: title)
        for book in books where book != title { count(source: book) }
    }

    /// Counts one imported record under its book.
    mutating func count(source title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            unsourcedCount += 1
        } else {
            sourceCounts[trimmed, default: 0] += 1
        }
    }

    private func packTable(_ creatures: [Creature]) -> [String] {
        var lines = [
            "\(creatureCount) creatures and complex hazards, \(glossaryCount) glossary entries, "
                + "\(glossaryNameCount) names for player character cards.", "",
            "They come from \(sourceCounts.count) book titles; \(unsourcedCount) creatures and entries name none.", "",
            "| Pack | Creatures | Hazards |",
            "|---|---:|---:|"
        ]
        let byPack = Dictionary(grouping: creatures) { "\($0.game.rawValue).\($0.source.pack)" }
        for (pack, members) in byPack.sorted(by: { $0.key < $1.key }) {
            let hazards = members.filter { $0.kind == .hazard }.count
            let counts = [members.count - hazards, hazards]
            lines.append("| \(pack) | " + counts.map(String.init).joined(separator: " | ") + " |")
        }
        return lines
    }
}
