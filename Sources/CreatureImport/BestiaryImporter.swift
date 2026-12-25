import Bestiary
import Foundation

/// Where the import reads from and writes to.
public struct ImportConfiguration: Sendable {
    /// The pf2e system repository, such as `~/git/pf2e`.
    public var repository: URL
    /// The `Generated` folder.
    public var outputDirectory: URL
    /// Where the optional `art-overrides.json` lives.
    public var configurationDirectory: URL

    public init(repository: URL, outputDirectory: URL, configurationDirectory: URL) {
        self.repository = repository
        self.outputDirectory = outputDirectory
        self.configurationDirectory = configurationDirectory
    }
}

/// Runs the whole import: creatures, conditions, the glossary and the output files. Art is matched on the device,
/// from the user's own PDFs; the import only passes on `art-overrides.json`.
public struct BestiaryImporter {
    public var configuration: ImportConfiguration

    public init(configuration: ImportConfiguration) {
        self.configuration = configuration
    }

    public func run() throws -> ImportReport {
        let scanner = PackScanner(repository: configuration.repository)
        var text = try makeConverter(scanner: scanner)
        var glossaryIndex = try PlayerCompendium.link(scanner: scanner, links: text.links)
        var report = ImportReport()
        let creatures = try readCreatures(scanner: scanner, text: &text, report: &report)
        let conditions = try ConditionImporter.conditions(scanner: scanner, text: &text)
        for book in text.takeEmbeddedBooks() { report.count(source: book) }
        let glossary = readGlossary(text: text, report: &report)
        PlayerCompendium.addTraits(of: glossary, to: &glossaryIndex)
        report.glossaryNameCount = glossaryIndex.count
        let writer = BestiaryWriter(outputDirectory: configuration.outputDirectory)
        let bestiary = ImportedBestiary(
            creatures: creatures, conditions: conditions, glossary: glossary, glossaryIndex: glossaryIndex
        )
        try writer.write(bestiary, revision: revision())
        try copyArtOverrides()
        try writer.writeReport(report.markdown(creatures: creatures))
        return report
    }

    /// A converter that links and embeds the entries of both systems' Item packs.
    private func makeConverter(scanner: PackScanner) throws -> RulesTextConverter {
        let languages = configuration.repository.appendingPathComponent("static/lang")
        let localizer = try Localizer(languageDirectory: languages)
        let compendium = try CompendiumIndex(scanner: scanner)
        let traits = TraitGlossary(repository: configuration.repository, localizer: localizer)
        return RulesTextConverter(localizer: localizer, links: LinkResolver(compendium: compendium, traits: traits),
                                  embeds: EmbedResolver(compendium: compendium))
    }

    private func readCreatures(
        scanner: PackScanner, text: inout RulesTextConverter, report: inout ImportReport
    ) throws -> [Creature] {
        var parser = CreatureParser(text: text)
        var creatures: [Creature] = []
        for pack in try scanner.actorPacks() {
            for file in scanner.documentFiles(in: pack) {
                let document = try JSONValue(contentsOf: file)
                // Keyed by the pack's name in links (`Compendium.pf2e.<name>.Actor.<id>`), which can differ
                // from its folder: The Fall of Plaguestone's is `fall-of-plaguestone-bestiary`.
                if let creature = parser.creature(from: document, game: pack.game, pack: pack.compendiumName) {
                    creatures.append(creature)
                    report.count(creature, from: document, embedding: parser.text.takeEmbeddedBooks())
                }
            }
        }
        text = parser.text
        report.creatureCount = creatures.count
        return creatures.sorted { $0.key < $1.key }
    }

    /// Every entry linked from what was read before, counted in the report under its books.
    private func readGlossary(text: RulesTextConverter, report: inout ImportReport) -> [GlossaryEntry] {
        var parser = GlossaryEntryParser(text: text)
        let glossary = GlossaryBuilder.entries(parser: &parser)
        report.glossaryCount = glossary.count
        for entry in glossary {
            report.count(source: text.links.bookTitle(of: entry.id),
                         embedding: parser.embeddedBooks[entry.id, default: []])
        }
        report.unparsedEnrichers = Dictionary(parser.text.unparsedEnrichers.map { ($0, 1) }, uniquingKeysWith: +)
        report.leftOutEmbeds = parser.text.leftOutEmbeds
        return glossary
    }

    /// Creature names whose art has another name in the PDFs, for matching art on the device.
    private func copyArtOverrides() throws {
        let overrides = configuration.configurationDirectory.appendingPathComponent("art-overrides.json")
        let destination = configuration.outputDirectory.appendingPathComponent("Bestiary/art-overrides.json")
        try? FileManager.default.removeItem(at: destination)
        guard FileManager.default.fileExists(atPath: overrides.path) else { return }
        try FileManager.default.copyItem(at: overrides, to: destination)
    }

    private func revision() -> String {
        let head = configuration.repository.appendingPathComponent(".git/HEAD")
        let contents = try? String(contentsOf: head, encoding: .utf8)
        guard let reference = contents?.trimmingCharacters(in: .whitespacesAndNewlines) else { return "" }
        guard reference.hasPrefix("ref: ") else { return reference }
        let refFile = configuration.repository.appendingPathComponent(".git/" + reference.dropFirst(5))
        let commit = try? String(contentsOf: refFile, encoding: .utf8)
        return commit?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
