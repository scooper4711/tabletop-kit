import Foundation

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
public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = URLSessionHTTPClient.ephemeralSession()) {
        self.session = session
    }

    /// A session of its own that keeps cookies in memory only and caches nothing.
    public static func ephemeralSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }

    public func send(_ request: URLRequest) async throws -> HTTPResponse {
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
