import Foundation

/// Where an app looks up the adventures Paizo has published.
public protocol AdventureSearching: Sendable {
    /// The published adventures of these campaigns whose code or title contains the text.
    func adventures(matching text: String, in campaigns: [SocietyCampaign]) async throws -> AdventureSearchResults
}

public struct AdventureSearchResults: Hashable, Sendable {
    public var adventures: [PublishedAdventure]
    /// False when the catalog had more matches than the search read.
    public var isComplete: Bool

    public static let none = AdventureSearchResults(adventures: [], isComplete: true)

    public init(adventures: [PublishedAdventure], isComplete: Bool) {
        self.adventures = adventures
        self.isComplete = isComplete
    }
}

/// Searches Warhorn's catalog of scenarios (warhorn.net), which lists every Organized Play adventure with its
/// levels, tags and cover. Only the text being searched for is sent.
public struct WarhornCatalog: AdventureSearching {
    static let operation = "Searching Warhorn's catalog"
    static let pageSize = 100
    /// The pages one search reads at most. Warhorn answers with other games' scenarios and events' own entries
    /// too, a hundred to a page in the order of their names, so the adventures behind a common word such as
    /// "dragon" come after a dozen pages of them. Warhorn allows an address 300 requests in five minutes.
    static let longestSearch = 15
    /// A shorter text that isn't a number matches too much to be worth asking for.
    static let shortestText = 3
    // swiftlint:disable:next force_unwrapping
    static let endpoint = URL(string: "https://warhorn.net/graphql")!

    private let http: any HTTPClient

    public init(http: any HTTPClient) {
        self.http = http
    }

    @available(*, deprecated, message: "Sends no app name: use init(http: URLSessionHTTPClient(appName:)) (tabletop-kit#175)")
    public init() {
        self.init(http: URLSessionHTTPClient(session: URLSessionHTTPClient.ephemeralSession()))
    }

    public func adventures(
        matching text: String, in campaigns: [SocietyCampaign]
    ) async throws -> AdventureSearchResults {
        let texts = Self.searchTexts(for: text, campaigns: campaigns)
        let found = try await withThrowingTaskGroup(of: AdventureSearchResults.self) { group in
            for text in texts {
                group.addTask { try await matches(of: text, in: campaigns) }
            }
            return try await group.reduce(into: AdventureSearchResults.none) { all, some in
                all.adventures += some.adventures
                all.isComplete = all.isComplete && some.isComplete
            }
        }
        return AdventureSearchResults(adventures: Self.merged(found.adventures), isComplete: found.isComplete)
    }

    /// What to ask Warhorn for. It names a scenario "PFS2 6-04: An Enkindled Carnival", so a number is asked for
    /// under each campaign's code: "6-0" alone is in thousands of names, "PFS2 6-0" in a few dozen.
    static func searchTexts(for text: String, campaigns: [SocietyCampaign]) -> [String] {
        let needle = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "–", with: "-")
        let number = needle.hasPrefix("#") ? String(needle.dropFirst()) : needle
        if number.firstMatch(of: numberPattern) != nil {
            return campaigns.map { "\($0.shortName) \(number)" }
        }
        return needle.count >= shortestText && !campaigns.isEmpty ? [needle] : []
    }

    /// One adventure each, sorted. Warhorn lists some twice, and one adventure can match two search texts.
    static func merged(_ adventures: [PublishedAdventure]) -> [PublishedAdventure] {
        var seen = Set<String>()
        let unique = adventures.filter { seen.insert("\($0.campaign.shortName)|\($0.title)").inserted }
        return unique.sorted(by: PublishedAdventure.isBefore)
    }

    private func matches(of text: String, in campaigns: [SocietyCampaign]) async throws -> AdventureSearchResults {
        var adventures: [PublishedAdventure] = []
        var cursor: String?
        for _ in 0..<Self.longestSearch {
            let page = try await page(of: text, after: cursor)
            adventures += page.scenarios.compactMap(\.adventure).filter { campaigns.contains($0.campaign) }
            guard let next = page.nextCursor else {
                return AdventureSearchResults(adventures: adventures, isComplete: true)
            }
            cursor = next
        }
        return AdventureSearchResults(adventures: adventures, isComplete: false)
    }

    private func page(of text: String, after cursor: String?) async throws -> WarhornPage {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(WarhornQuery(text: text, after: cursor))
        let response = try await http.send(request)
        guard (200..<300).contains(response.statusCode) else {
            throw CatalogError(operation: Self.operation, reason: Self.reason(forStatus: response.statusCode))
        }
        return try WarhornPage(reply: response.data)
    }

    private static func reason(forStatus status: Int) -> String {
        status == 429
            ? "Warhorn is asking the app to slow down for a few minutes"
            : "Warhorn answered with HTTP \(status)"
    }

    // Regex is not Sendable, but this literal is never mutated, so sharing it is safe.

    /// A season and a dash, as in "6-", "6-04" or "10-1".
    nonisolated(unsafe) private static let numberPattern = /^\d+-/
}
