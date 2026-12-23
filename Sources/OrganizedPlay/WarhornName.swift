/// The names Warhorn gives adventures. A type of its own, so that an app with a `PublishedAdventure` of its own can
/// import it alone: `import enum OrganizedPlay.WarhornName`.
public enum WarhornName {
    /// The title the way paizo.com spells it: "PFS2 6-04: An Enkindled Carnival" becomes "#6-04: An Enkindled
    /// Carnival", and "PF2 Bounty 10: Hillcross Roundup" becomes "Bounty #10: Hillcross Roundup". For names an app got
    /// from Warhorn in another way than by `WarhornCatalog`.
    public static func paizoTitle(of name: String) -> String {
        name.replacing(campaignPattern, with: "")
            .replacing(seasonPattern) { "#\($0.1)" }
            .replacing(numberPattern) { "\($0.1) #\($0.2)" }
    }

    // Regex is not Sendable, but these literals are never mutated, so sharing them is safe.

    /// "PFS2 ", "SFS1: ", "PF2 ", "SF1 " or "PFS " in front of a name.
    nonisolated(unsafe) private static let campaignPattern = /^[PS]FS?\d?:?\ /
    nonisolated(unsafe) private static let seasonPattern = /^(\d+-\w+)/
    nonisolated(unsafe) private static let numberPattern = /^(Bounty|Intro|Quest|One-Shot) (\d+)/
}
