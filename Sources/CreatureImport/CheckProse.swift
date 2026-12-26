/// Prose for a check without a fixed DC: "basic Reflex save" or "Athletics check against Fortitude DC".
///
/// The sentence around an enricher often says "save", or whose DC it is, itself. So the words added here are marked
/// until the text after the enricher is known, and `settled(in:)` leaves out what the sentence says again: "basic
/// Reflex save against class DC", followed by " save", is printed with one "save".
struct CheckProse {
    let statistic: String
    let isBasic: Bool
    /// The DC to meet, as in "against Fortitude DC"; empty where the enricher names none.
    let defense: String

    private static let saves: Set<String> = ["fortitude", "reflex", "will"]
    /// Private-use characters around each added word; no rules text has them.
    private static let mark = "\u{E000}"

    init(parameters fields: [String: String]) {
        statistic = fields["type"] ?? fields[""] ?? ""
        isBasic = fields["basic"] != nil
        let name = fields["defense"] ?? fields["against"]
        defense = name.map { " against \($0 == "class" ? "class" : $0.capitalized) DC" } ?? ""
    }

    var marked: String {
        let kind = Self.saves.contains(statistic) ? " save" : " check"
        return (isBasic ? "basic " : "") + statistic.capitalized + Self.mark + kind + Self.mark + defense + Self.mark
    }

    /// The text with every marked check in its final words. The sentence's own word comes before the DC.
    /// A flat check keeps its DC as a token, which every view prints as "DC 5 flat check", so its "check" goes too.
    static func settled(in text: String) -> String {
        let text = text.replacing(#/(?<token>\{\{check:flat:\d+\}\})\ check\b/#) { String($0.token) }
        guard text.contains(mark) else { return text }
        let pattern = #/
            \u{E000}(?<kind>[^\u{E000}]*)\u{E000}(?<defense>[^\u{E000}]*)\u{E000}
            (?<ownKind>\ (?:saves?|saving\ throws?|checks?)\b)?
            (?<ownDefense>\ against\ [^.;,<]{0,60}?\bDC\b)?
        /#
        return text.replacing(pattern) { match in
            let own = match.ownKind.map(String.init) ?? ""
            let isSameKind = own.hasPrefix(" check") == (match.kind == " check")
            // "a Reflex save check" keeps both words: they are not the same thing said twice.
            let kind = own.isEmpty ? String(match.kind) : isSameKind ? own : match.kind + own
            return kind + (match.ownDefense.map(String.init) ?? String(match.defense))
        }
    }
}
