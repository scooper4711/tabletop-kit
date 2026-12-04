import Foundation

/// An adventure Paizo published for Organized Play, as a catalog lists it.
public struct PublishedAdventure: Hashable, Sendable {
    public let campaign: SocietyCampaign
    /// The title the way paizo.com spells it: "#6-04: An Enkindled Carnival", "Bounty #10: Hillcross Roundup".
    public let title: String
    public var levelRange: ClosedRange<Int>?
    public var isRepeatable = false
    public var coverArt: URL?

    public init(campaign: SocietyCampaign, title: String) {
        self.campaign = campaign
        self.title = title
    }

    /// The title's part before its first colon when that holds a number ("#6-04", "Bounty #10"), or empty. paizo.com's
    /// reporting form lists each scenario starting with it.
    public var code: String {
        guard let colon = title.firstRange(of: ": ") else { return "" }
        let prefix = String(title[..<colon.lowerBound])
        return prefix.contains("#") ? prefix : ""
    }

    /// By campaign, then by title with numbers in order ("#6-04" before "#6-10").
    static func isBefore(_ first: PublishedAdventure, _ second: PublishedAdventure) -> Bool {
        if first.campaign != second.campaign { return first.campaign.sortOrder < second.campaign.sortOrder }
        return first.title.localizedStandardCompare(second.title) == .orderedAscending
    }
}
