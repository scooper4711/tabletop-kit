import Foundation
import Testing
@testable import OrganizedPlay

/// Answers every request with a fixed page, so the client is tested without the network.
private final class FixedAnswer: URLProtocol {
    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: 418, httpVersion: "HTTP/1.1", headerFields: [:])
        else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("teapot".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

struct URLSessionHTTPClientTests {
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
