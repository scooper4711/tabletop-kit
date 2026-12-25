/// What an `@Embed[Compendium.pf2e.actionspf2e.Item.abc inline header=true]` asks for: the entry to show in place,
/// and how.
public struct EmbedRequest: Hashable, Sendable {
    /// The link to the entry, such as `Compendium.pf2e.actionspf2e.Item.abc`.
    public let link: String
    /// The words after it, such as `inline` and `header=true`.
    public let options: Set<String>

    /// - Parameter argument: What stands between the enricher's brackets.
    public init(argument: String) {
        let words = argument.split(whereSeparator: \.isWhitespace).map(String.init)
        link = words.first ?? ""
        options = Set(words.dropFirst())
    }

    /// The text with each embed that is alone in a paragraph taken out of it, since what it brings in is paragraphs.
    public static func unwrappingParagraphs(in html: String) -> String {
        html.replacing(/<p>\s*(?<embed>@Embed\[[^\]]*\](?:\{[^}]*\})?)\s*<\/p>/) { String($0.output.embed) }
    }
}
