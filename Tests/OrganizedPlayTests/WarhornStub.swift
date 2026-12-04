import Foundation
@testable import OrganizedPlay

/// A scenario the way Warhorn's API answers with it.
struct Listed: Sendable {
    var name: String
    var campaign: String? = "PFS2"
    var levels: [Int?] = [1, 4]
    var tags: [String] = []
    var isCustom = false
    var cover: String?

    var json: [String: Any] {
        [
            "name": name, "minLevel": levels[0] ?? NSNull(), "maxLevel": levels[1] ?? NSNull(), "isCustom": isCustom,
            "coverArtUrl": cover ?? NSNull(), "campaign": campaign.map { ["code": $0] } ?? NSNull(),
            "tags": tags.map { ["name": $0] }
        ]
    }

    func scenario() throws -> WarhornScenario {
        try JSONDecoder().decode(WarhornScenario.self, from: JSONSerialization.data(withJSONObject: json))
    }

    func adventure() throws -> PublishedAdventure? {
        try scenario().adventure
    }
}

/// Stands in for warhorn.net: answers each search text with its pages, and records what was asked.
final class WarhornStub: HTTPClient, @unchecked Sendable {
    struct Asked: Equatable {
        let text: String
        let after: String?
    }

    private let lock = NSLock()
    private var pages: [String: [[Listed]]] = [:]
    private var asked: [Asked] = []
    private var sent: [URLRequest] = []
    var status = 200
    /// Every page claims another one follows, as a search with endless matches would.
    var isEndless = false

    func answer(_ text: String, pages: [[Listed]]) {
        lock.withLock { self.pages[text] = pages }
    }

    var questions: [Asked] { lock.withLock { asked } }
    var requests: [URLRequest] { lock.withLock { sent } }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
        let variables = body?["variables"] as? [String: Any] ?? [:]
        let question = Asked(text: variables["query"] as? String ?? "", after: variables["after"] as? String)
        let listed = lock.withLock { () -> [[Listed]] in
            asked.append(question)
            sent.append(request)
            return pages[question.text] ?? [[]]
        }
        let index = Int(question.after ?? "0") ?? 0
        let hasNext = isEndless || index + 1 < listed.count
        let reply: [String: Any] = ["data": ["globalScenarios": [
            "nodes": listed[min(index, listed.count - 1)].map(\.json),
            "pageInfo": ["hasNextPage": hasNext, "endCursor": "\(index + 1)"]
        ]]]
        return HTTPResponse(data: try JSONSerialization.data(withJSONObject: reply), statusCode: status)
    }
}
