import Foundation
import TablesideShared
import Testing
@testable import OrganizedPlay

/// Answers every request with a fixed page, so the client is tested without the network, and keeps each request's
/// User-Agent.
private final class FixedAnswer: URLProtocol {
    nonisolated(unsafe) static var userAgents: [String] = []

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.userAgents.append(request.value(forHTTPHeaderField: "User-Agent") ?? "")
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: 418, httpVersion: "HTTP/1.1", headerFields: [:])
        else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("teapot".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@Suite(.serialized) struct URLSessionHTTPClientTests {
    private func stubbedSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FixedAnswer.self]
        return URLSession(configuration: configuration)
    }

    @Test func eachRequestNamesTheApp() async throws {
        FixedAnswer.userAgents = []
        let userAgent = TablesideUserAgent.value(app: "Turnkeeper", version: "1.4")
        let client = URLSessionHTTPClient(session: stubbedSession(), userAgent: userAgent)
        let url = try #require(URL(string: "https://warhorn.net/graphql"))
        _ = try await client.send(URLRequest(url: url))
        _ = try await client.send(URLRequest(url: url))
        #expect(FixedAnswer.userAgents == [userAgent, userAgent])
        #expect(userAgent == "Turnkeeper/1.4 (Tableside Toolkit; +https://www.tablesidetoolkit.com)")
    }

    @Test func anAppNameWithASpaceIsSentWithout() async throws {
        FixedAnswer.userAgents = []
        let client = URLSessionHTTPClient(session: stubbedSession(),
                                          userAgent: TablesideUserAgent.value(app: "Chronicle Keeper", version: "1"))
        let url = try #require(URL(string: "https://warhorn.net/graphql"))
        _ = try await client.send(URLRequest(url: url))
        #expect(FixedAnswer.userAgents.first?.hasPrefix("ChronicleKeeper/1 (") == true)
    }

    @Test func aRequestsOwnUserAgentWins() async throws {
        FixedAnswer.userAgents = []
        let client = URLSessionHTTPClient(session: stubbedSession(), userAgent: "Turnkeeper/1.4")
        var request = URLRequest(url: try #require(URL(string: "https://warhorn.net/graphql")))
        request.setValue("Probe/1", forHTTPHeaderField: "User-Agent")
        _ = try await client.send(request)
        #expect(FixedAnswer.userAgents == ["Probe/1"])
    }

    @Test func aTestHostWithoutAVersionSaysZero() {
        #expect(TablesideUserAgent.forRunningApp(named: "PawnShop", bundle: Bundle(for: FixedAnswer.self))
            == "PawnShop/0 (Tableside Toolkit; +https://www.tablesidetoolkit.com)")
    }

    @Test func returnsTheStatusTheBodyAndWhereItEnded() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FixedAnswer.self]
        let client = URLSessionHTTPClient(session: URLSession(configuration: configuration))
        let url = try #require(URL(string: "https://warhorn.net/graphql"))
        let response = try await client.send(URLRequest(url: url))
        #expect(response.statusCode == 418)
        #expect(response.data == Data("teapot".utf8))
        #expect(response.finalURL == url)
    }

    @Test func theDefaultSessionKeepsNothingOnDisk() {
        let configuration = URLSessionHTTPClient.ephemeralSession().configuration
        #expect(configuration.urlCache == nil)
        #expect(configuration.requestCachePolicy == .reloadIgnoringLocalCacheData)
        #expect(configuration.httpCookieStorage !== HTTPCookieStorage.shared)
    }
}
