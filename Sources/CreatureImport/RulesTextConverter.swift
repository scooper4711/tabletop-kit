import Bestiary
import Foundation

/// Converts Foundry description HTML, enrichers included, into `RulesText`.
public struct RulesTextConverter {
    private var enrichers: EnricherConverter

    public init(localizer: Localizer) {
        self.init(localizer: localizer, links: LinkResolver())
    }

    /// A converter that also prints the entries a text embeds, read from the pf2e system repository. Whoever ships the
    /// text credits their books too: see `takeEmbeddedBooks`.
    public init(localizer: Localizer, embedsFrom repository: URL) throws {
        let compendium = try CompendiumIndex(scanner: PackScanner(repository: repository))
        self.init(localizer: localizer, links: LinkResolver(), embeds: EmbedResolver(compendium: compendium))
    }

    init(localizer: Localizer, links: LinkResolver, embeds: EmbedResolver? = nil) {
        enrichers = EnricherConverter(localizer: localizer, links: links, embeds: embeds)
    }

    /// Where links in the text lead.
    var links: LinkResolver { enrichers.links }

    /// Enricher names that could not be converted so far, for the import report.
    public var unparsedEnrichers: [String] { enrichers.unparsed }

    /// Embeds left out so far, each with the reason → how often, for the import report.
    public var leftOutEmbeds: [String: Int] { enrichers.embeds?.leftOut ?? [:] }

    /// The titles of the books whose entries were embedded in the texts converted since the last call. They need a
    /// credit like the text's own book. An empty title stands for an embedded entry that names no book.
    public func takeEmbeddedBooks() -> Set<String> { enrichers.embeds?.takeBooks() ?? [] }

    /// The text as `RulesText`, with formulas worked out from `values` (R4.4).
    public mutating func convert(_ html: String, values: FormulaValues = FormulaValues()) -> RulesText {
        guard !html.isEmpty else { return RulesText() }
        return RulesText(HTMLFlattener.markup(from: enrichers.convert(html, values: values)))
    }
}
