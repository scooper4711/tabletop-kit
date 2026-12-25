import Foundation

/// Why the attribution notices couldn't be made. Every problem source is listed, not just the first.
public enum AttributionError: Error, Equatable, CustomStringConvertible {
    /// A source the import used can't be attributed: unknown, missing facts, or covered by neither license.
    public struct Problem: Hashable, Sendable {
        /// The reason of a source that the catalog has under no title.
        static let unknown = "not in the catalog"

        public let title: String
        public let reason: String
    }

    case unattributedSources([Problem])
    case duplicateTitles([String])
    case unreadableCatalog(String, String)
    case malformedTally(line: Int, String)

    public var description: String {
        switch self {
        case .unattributedSources(let problems):
            let lines = problems.map { "  \($0.title): \($0.reason)" }.joined(separator: "\n")
            return "Writing the attribution notices failed: \(problems.count) sources can't be attributed. " +
                "Add them to tabletop-kit's source catalog, or leave their content out.\n\(lines)" +
                Self.newEntries(problems)
        case .duplicateTitles(let titles):
            return "Reading the source catalog failed: titles listed twice: \(titles.joined(separator: "; "))"
        case .unreadableCatalog(let name, let reason):
            return "Reading the source catalog \(name) failed: \(reason)"
        case .malformedTally(let line, let text):
            return "Reading the source list failed at line \(line), not \"title<TAB>count\": \(text)"
        }
    }

    /// What to paste into the catalog for the sources it doesn't know, or nothing when it knows them all.
    private static func newEntries(_ problems: [Problem]) -> String {
        let unknown = problems.filter { $0.reason == Problem.unknown }
        guard !unknown.isEmpty else { return "" }
        let entries = unknown.map { problem in
            """
              {
                "title": \(quoted(problem.title)),
                "license": "orc or ogl, as the game data says",
                "notice": "the book's own credit line: Title © Year, Paizo Inc.; Authors: …",
                "reference": "where you read it"
              }
            """
        }
        return "\n\nFor a book that isn't there under another title (then add this one to its \"aliases\"), add to " +
            "Sources/SourceAttribution/Resources/source-catalog.json in tabletop-kit, and release it:\n" +
            entries.joined(separator: ",\n")
    }

    /// The text as a JSON string.
    private static func quoted(_ text: String) -> String {
        let escaped = text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}
