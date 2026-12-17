import Foundation
import TablesideShared

public struct HTTPResponse: Sendable {
    public let data: Data
    public let statusCode: Int
    public let finalURL: URL?

    public init(data: Data, statusCode: Int = 200, finalURL: URL? = nil) {
        self.data = data
        self.statusCode = statusCode
        self.finalURL = finalURL
    }
}

/// The network access the library needs. Tests replace it with a stub.
public protocol HTTPClient: Sendable {
    func send(_ request: URLRequest) async throws -> HTTPResponse
}

/// `HTTPClient` backed by a `URLSession`. By default the session is ephemeral: its cookies, such as a paizo.com
/// sign-in, and its cache stay in memory and are never written to disk or sent with another client's requests.
/// Made with the app's name, it names the app on every request (`TablesideUserAgent`).
public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession
    /// Headers set on each request that doesn't set them itself.
    private let headers: [String: String]

    /// A client of an ephemeral session that sends `TablesideUserAgent.forRunningApp(named: appName)`.
    public init(appName: String) {
        self.init(session: Self.ephemeralSession(), userAgent: TablesideUserAgent.forRunningApp(named: appName))
    }

    /// A client of `session` that sends `userAgent`.
    public init(session: URLSession, userAgent: String) {
        self.session = session
        headers = ["User-Agent": userAgent]
    }

    /// A client of `session` that sends the session's own User-Agent.
    public init(session: URLSession) {
        self.session = session
        headers = [:]
    }

    @available(*, deprecated, message: "Sends no app name: use init(appName:) (tabletop-kit#175)")
    public init() {
        self.init(session: Self.ephemeralSession())
    }

    /// A session of its own that keeps cookies in memory only and caches nothing.
    public static func ephemeralSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }

    public func send(_ request: URLRequest) async throws -> HTTPResponse {
        var request = request
        for (field, value) in headers where request.value(forHTTPHeaderField: field) == nil {
            request.setValue(value, forHTTPHeaderField: field)
        }
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        return HTTPResponse(data: data, statusCode: status, finalURL: response.url)
    }
}

/// A catalog's answer wasn't one the library could use.
public struct CatalogError: Error, Equatable, CustomStringConvertible {
    public let operation: String
    public let reason: String

    public init(operation: String, reason: String) {
        self.operation = operation
        self.reason = reason
    }

    public var description: String { "\(operation) failed: \(reason)" }

    /// Whether the error means there's no connection, rather than a catalog that refused or answered oddly.
    public static func isOffline(_ error: Error) -> Bool {
        guard let urlError = error as? URLError else { return false }
        return offlineCodes.contains(urlError.code)
    }

    private static let offlineCodes: Set<URLError.Code> = [
        .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff
    ]
}
