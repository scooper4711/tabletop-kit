import Foundation
import TablesideAccounts

/// How many sign-ins each launch of an app sends. A service that refuses the password should see one at the first
/// launch and none after it: `[1, 0, 0]`. A test that keeps one session alive can't see what a launch does.
///
/// - Parameters:
///   - launches: how many launches to try.
///   - counted: how many sign-ins the made-up service has seen so far.
///   - launch: makes the app's session anew from the same stored account and settings, as a launch does, through
///     the app's real wiring, and waits for everything the app starts by itself.
public func signInsPerLaunch(
    _ launches: Int = 3, counted: () async -> Int, launch: () async throws -> Void
) async rethrows -> [Int] {
    var sent: [Int] = []
    for _ in 0..<launches {
        let before = await counted()
        try await launch()
        sent.append(await counted() - before)
    }
    return sent
}

/// A made-up service that counts the sign-ins it sees. It answers each as told, or not at all.
public actor CountingService {
    public enum Behavior: Sendable {
        case accepts
        case refuses
        /// The answer gets lost: the sign-in arrives, and the app hears nothing.
        case losesAnswer
    }

    public private(set) var signIns = 0
    private var behavior: Behavior

    public init(_ behavior: Behavior) {
        self.behavior = behavior
    }

    public func change(to behavior: Behavior) {
        self.behavior = behavior
    }

    /// Takes a moment, so that two callers meet.
    public func signIn(_ credentials: Credentials) async throws -> SignInAnswer {
        signIns += 1
        let behavior = behavior
        try await Task.sleep(for: .milliseconds(20))
        switch behavior {
        case .accepts: return .accepted
        case .refuses: return .refused(saying: "That email address and password combination is not valid.")
        case .losesAnswer: throw URLError(.timedOut)
        }
    }
}

/// Keeps the account in memory with a date, as a Keychain item that syncs has one.
/// `@unchecked Sendable`: `lock` guards `kept`.
public final class DatedCredentialStore: CredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: KeptCredentials?
    private var changes = 0.0

    public init(_ credentials: Credentials? = nil) {
        if let credentials { save(credentials) }
    }

    public func load() -> Credentials? { loadKept()?.credentials }
    public func loadKept() -> KeptCredentials? { lock.withLock { kept } }

    /// Also what another device's change looks like: other credentials, or the same ones, with a new date.
    public func save(_ credentials: Credentials) {
        lock.withLock {
            changes += 1
            kept = KeptCredentials(credentials, modified: Date(timeIntervalSince1970: 1_800_000_000 + changes))
        }
    }

    public func delete() { lock.withLock { kept = nil } }
}
