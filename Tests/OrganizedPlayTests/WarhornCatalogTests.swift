import Foundation
import Testing
@testable import OrganizedPlay

struct WarhornCatalogTests {
    private let carnival = Listed(name: "PFS2 6-04: An Enkindled Carnival", levels: [3, 6])
    private let submerged = Listed(name: "SFS1 6-04: Secrets Long Submerged", campaign: "SFS1", levels: [9, 12])

    @Test(arguments: [
        ("6-04", ["PFS2 6-04", "SFS1 6-04"]),
        (" #6–0 ", ["PFS2 6-0", "SFS1 6-0"]),
        ("10-", ["PFS2 10-", "SFS1 10-"]),
        ("Carnival", ["Carnival"]),
        ("Quest #14", ["Quest #14"]),
        ("ca", []),
        ("", [])
    ])
    func asksForANumberUnderEachCampaignsCode(typed: String, asked: [String]) {
        #expect(WarhornCatalog.searchTexts(for: typed, campaigns: [.pathfinder2, .starfinder1]) == asked)
    }

    @Test func findsANumberInEveryCampaign() async throws {
        let stub = WarhornStub()
        stub.answer("PFS2 6-04", pages: [[carnival, Listed(name: "PFS2 6-04 at our store", isCustom: true)]])
        stub.answer("SFS1 6-04", pages: [[submerged]])
        let found = try await WarhornCatalog(http: stub).adventures(matching: "6-04", in: [.starfinder1, .pathfinder2])
        #expect(found.adventures.map(\.title) == ["#6-04: An Enkindled Carnival", "#6-04: Secrets Long Submerged"])
        #expect(found.adventures.map(\.campaign) == [.pathfinder2, .starfinder1])
        #expect(found.isComplete)
        #expect(Set(stub.questions.map(\.text)) == ["PFS2 6-04", "SFS1 6-04"])
    }

    @Test func sendsAGraphQLQueryForAHundredScenarios() async throws {
        let stub = WarhornStub()
        _ = try await WarhornCatalog(http: stub).adventures(matching: "Carnival", in: [.pathfinder2])
        let request = try #require(stub.requests.first)
        let body = try #require(try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any])
        #expect(request.url?.absoluteString == "https://warhorn.net/graphql")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect((body["query"] as? String)?.contains("globalScenarios(query: $query") == true)
        #expect((body["variables"] as? [String: Any])?["first"] as? Int == 100)
    }

    @Test func readsEveryPageAndKeepsOnlyTheChosenCampaignsOnce() async throws {
        let stub = WarhornStub()
        stub.answer("Carnival", pages: [
            [Listed(name: "Carnival of Tears", campaign: "DDAL")], [carnival, carnival],
            [Listed(name: "SFS1 2-02: Carnival Station", campaign: "SFS1")]
        ])
        let found = try await WarhornCatalog(http: stub).adventures(matching: "Carnival", in: [.pathfinder2])
        #expect(found.adventures.map(\.title) == ["#6-04: An Enkindled Carnival"])
        #expect(found.isComplete)
        #expect(stub.questions.map(\.after) == [nil, "1", "2"])
    }

    @Test func sortsNumbersInOrder() {
        let titles = ["#6-10: B", "#6-04: A", "#6-1: C"].map { PublishedAdventure(campaign: .pathfinder2, title: $0) }
        let starfinder = PublishedAdventure(campaign: .starfinder2, title: "#1-01: S")
        let merged = WarhornCatalog.merged([starfinder] + titles)
        #expect(merged.map(\.title) == ["#6-1: C", "#6-04: A", "#6-10: B", "#1-01: S"])
    }

    @Test func stopsReadingACommonWordAndSaysThereIsMore() async throws {
        let stub = WarhornStub()
        stub.isEndless = true
        stub.answer("the", pages: [[carnival]])
        let found = try await WarhornCatalog(http: stub).adventures(matching: "the", in: [.pathfinder2])
        #expect(!found.isComplete)
        #expect(found.adventures.count == 1)
        #expect(stub.questions.count == WarhornCatalog.longestSearch)
    }

    @Test func asksNothingForTooLittleTextOrNoCampaign() async throws {
        let stub = WarhornStub()
        let catalog = WarhornCatalog(http: stub)
        #expect(try await catalog.adventures(matching: "ca", in: [.pathfinder2]) == .none)
        #expect(try await catalog.adventures(matching: "Carnival", in: []) == .none)
        #expect(try await catalog.adventures(matching: "6-04", in: []) == .none)
        #expect(stub.questions.isEmpty)
    }

    @Test(arguments: [
        (500, "Warhorn answered with HTTP 500"), (429, "Warhorn is asking the app to slow down for a few minutes")
    ])
    func aRefusalFailsWithItsReason(status: Int, reason: String) async {
        let stub = WarhornStub()
        stub.status = status
        await #expect(throws: CatalogError(operation: "Searching Warhorn's catalog", reason: reason)) {
            try await WarhornCatalog(http: stub).adventures(matching: "Carnival", in: [.pathfinder2])
        }
    }

    @Test func tellsBeingOfflineApartFromOtherFailures() {
        let refused = CatalogError(operation: WarhornCatalog.operation, reason: "Warhorn answered with HTTP 500")
        #expect(CatalogError.isOffline(URLError(.notConnectedToInternet)))
        #expect(CatalogError.isOffline(URLError(.networkConnectionLost)))
        #expect(!CatalogError.isOffline(URLError(.timedOut)))
        #expect(!CatalogError.isOffline(refused))
        #expect(refused.description == "Searching Warhorn's catalog failed: Warhorn answered with HTTP 500")
    }
}
