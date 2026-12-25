import Bestiary
import Foundation

/// Replaces Foundry text enrichers (`@UUID`, `@Check`, `@Damage`, `@Template`, `@Localize`, `@Embed`, `[[/r …]]`)
/// with plain text or `RulesText` tokens. HTML is left in place for `HTMLFlattener`.
struct EnricherConverter {
    var localizer: Localizer
    let links: LinkResolver
    /// Where embedded entries come from; without it, an embed leaves only its label.
    let embeds: EmbedResolver?
    /// Enricher names that could not be converted, for the import report.
    private(set) var unparsed: [String] = []
    /// What the formulas' references are worth in the text being converted.
    private var values = FormulaValues()

    init(localizer: Localizer, links: LinkResolver, embeds: EmbedResolver? = nil) {
        self.localizer = localizer
        self.links = links
        self.embeds = embeds
    }

    mutating func convert(_ html: String, values: FormulaValues = FormulaValues()) -> String {
        let outerValues = self.values
        self.values = values
        defer { self.values = outerValues }
        var text = expandLocalizations(html, depth: 0)
        if embeds != nil { text = EmbedRequest.unwrappingParagraphs(in: text) }
        text = replaceInlineRolls(in: text)
        return replaceEnrichers(in: text)
    }

    private func expandLocalizations(_ html: String, depth: Int) -> String {
        guard depth < 4, html.contains("@Localize[") else { return html }
        let expanded = EnricherScanner.replace(in: html) { match in
            guard match.name == "Localize" else { return nil }
            return localizer.text(for: match.argument) ?? ""
        }
        return expandLocalizations(expanded, depth: depth + 1)
    }

    private mutating func replaceEnrichers(in html: String) -> String {
        var unparsedNames: [String] = []
        let result = EnricherScanner.replace(in: html) { match in
            if let converted = convert(match) { return converted }
            unparsedNames.append(match.name)
            return match.label ?? ""
        }
        unparsed += unparsedNames
        return result
    }

    private mutating func convert(_ match: EnricherMatch) -> String? {
        switch match.name {
        case "UUID": return link(match)
        case "Check":
            return Self.check(match).map { RulesRun.check($0).markup } ?? match.label ?? Self.checkText(match.argument)
        case "Damage": return damage(match)
        case "Template": return match.label ?? Self.template(match.argument)
        case "Embed": return embeds == nil ? nil : embed(match) ?? match.label ?? ""
        case "Compendium": return match.label ?? ""
        default: return nil
        }
    }

    /// The text of the entry an embed shows, with formulas worked out from that entry's own level. Only journals ask
    /// for the entry's name and traits above it (`header=true`), and no journal is converted here.
    private mutating func embed(_ match: EnricherMatch) -> String? {
        embeds?.text(of: EmbedRequest(argument: match.argument)) { document in
            let system = document["system"]
            return convert(system[path: "description.value"].string,
                           values: .level(system[path: "level.value"].int))
        }
    }

    /// A link to a compendium Item becomes a link run; any other link becomes its label.
    private func link(_ match: EnricherMatch) -> String {
        let name = Self.uuidName(match.argument)
        guard !name.isEmpty else { return "" }
        guard let target = links.link(compendium: match.argument) else { return match.label ?? name }
        return RulesRun.link(match.label ?? links.name(of: target) ?? name, target: target, .plain).markup
    }

    /// The linked document's name. Links to Foundry effect items are dropped; they only automate rules.
    private static func uuidName(_ argument: String) -> String {
        let name = argument.split(separator: ".").last.map(String.init) ?? ""
        return name.hasPrefix("Effect:") ? "" : name
    }

    private static func check(_ match: EnricherMatch) -> CheckReference? {
        let fields = parameters(match.argument)
        guard let dc = fields["dc"].flatMap({ Int($0) }) else { return nil }
        let statistic = fields["type"] ?? fields[""] ?? ""
        guard !statistic.isEmpty else { return nil }
        return CheckReference(statistic: statistic, difficultyClass: dc, isBasic: fields["basic"] != nil)
    }

    private static let saves: Set<String> = ["fortitude", "reflex", "will"]

    /// Prose for a check without a fixed DC: "basic Reflex save" or "Athletics check against Fortitude DC".
    private static func checkText(_ argument: String) -> String {
        let fields = parameters(argument)
        let statistic = fields["type"] ?? fields[""] ?? ""
        let isSave = saves.contains(statistic)
        var text = (fields["basic"] != nil ? "basic " : "") + statistic.capitalized + (isSave ? " save" : " check")
        if let defense = fields["defense"] ?? fields["against"] {
            text += " against \(defense == "class" ? "class" : defense.capitalized) DC"
        }
        return text
    }

    private static func template(_ argument: String) -> String {
        let fields = parameters(argument)
        let shape = fields["type"] ?? fields[""] ?? "area"
        guard let distance = fields["distance"] else { return shape }
        return "\(distance)-foot \(shape)"
    }

    /// Parses `reflex|dc:20|basic` into `["": "reflex", "dc": "20", "basic": ""]`.
    static func parameters(_ argument: String) -> [String: String] {
        var result: [String: String] = [:]
        for (index, field) in argument.split(separator: "|").enumerated() {
            let pair = field.split(separator: ":", maxSplits: 1).map(String.init)
            if pair.count == 2 {
                result[pair[0]] = pair[1]
            } else if index == 0 {
                result[""] = pair[0]
            } else {
                result[pair[0]] = ""
            }
        }
        return result
    }

    /// Damage as a damage run, its formulas worked out. A formula that still refers to something only known in
    /// play prints pf2e's label, or failing that its description in words.
    private func damage(_ match: EnricherMatch) -> String? {
        guard let parts = Self.damage(match.argument) else { return match.label }
        let wordings = parts.map { FormulaWording($0.formula, values: values) }
        guard wordings.contains(where: { !$0.isWorkedOut }) else {
            return RulesRun.damage(zip(parts, wordings).map { part, wording in
                var part = part
                part.formula = wording.start
                return part
            }).markup
        }
        // "1d6 fire (increasing by 1d6 at 3rd level and every 2 levels after)"
        return match.label ?? zip(parts, wordings).map { part, wording in
            wording.text(following: (part.isPersistent ? ["persistent"] : []) + (part.type.isEmpty ? [] : [part.type]))
        }.joined(separator: " plus ")
    }

    static func damage(_ argument: String) -> [DamagePart]? {
        let formulaSpec = EnricherScanner.splitTopLevel(argument, separator: "|").first ?? ""
        let parts = EnricherScanner.splitTopLevel(formulaSpec, separator: ",").compactMap(DamageFormula.part)
        return parts.isEmpty ? nil : parts
    }

    /// `[[/r 1d4 #Recharge]]{1d4 rounds}` becomes "1d4 rounds", and `[[/act demoralize]]` "Demoralize".
    private func replaceInlineRolls(in text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: #"\[\[/(\w+) ([^\]]*)\]\](?:\{([^}]*)\})?"#) else {
            return text
        }
        let source = text as NSString
        var result = ""
        var cursor = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: source.length)) {
            result += source.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            result += inlineRollText(match, in: source)
            cursor = match.range.location + match.range.length
        }
        return result + source.substring(from: cursor)
    }

    private func inlineRollText(_ match: NSTextCheckingResult, in source: NSString) -> String {
        if match.range(at: 3).location != NSNotFound { return source.substring(with: match.range(at: 3)) }
        let command = source.substring(with: match.range(at: 1))
        let body = source.substring(with: match.range(at: 2))
        let firstWord = body.split(separator: " ").first.map(String.init) ?? body
        if command == "act" { return firstWord.split(separator: "-").map(\.capitalized).joined(separator: " ") }
        let roll = body.split(separator: "#").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? body
        return FormulaWording(roll, values: values).text()
    }
}
