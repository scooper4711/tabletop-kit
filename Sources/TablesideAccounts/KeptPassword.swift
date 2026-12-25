import Foundation

/// How a service answered a sign-in.
public enum SignInAnswer: Sendable, Equatable {
    case accepted
    /// The service didn't let the account in, with its own words if it had any. Only for an answer the app
    /// recognizes as a refusal; for any other, such as an outage page, the app throws.
    case refused(saying: String)
}

/// Why the kept password wasn't sent, or didn't help.
public enum KeptPasswordError: Error, Equatable, LocalizedError {
    /// No account is kept.
    case noAccount
    /// The service refused the password, now (with its own words, if any) or earlier (empty).
    case refused(saying: String)
    /// The password was sent as often as it may be without an answer.
    case unanswered

    public var errorDescription: String? {
        switch self {
        case .noAccount: "Signing in failed: no account is set up."
        case .refused(""): "Signing in failed: the email address and password weren't accepted. Update your password "
            + "under Accounts."
        case .refused(let words): "Signing in failed: “\(words)” Update your password under Accounts."
        case .unanswered: "Signing in failed: the service didn't answer. Try again later."
        }
    }
}

/// Thrown by an attempt of `KeptPassword.signIn(with:)` whose password never left the device, as when it is offline
/// (#295). It isn't counted as sent, and the caller gets `reason`.
///
/// Only the app can tell. An attempt of several requests may have sent the password before a later one failed, and
/// `URLError.networkConnectionLost` or a timeout can come after the password went out: throw those as they are.
public struct PasswordNotSent: Error {
    public let reason: any Error

    public init(because reason: any Error) {
        self.reason = reason
    }
}

/// The only way an app sends the password it keeps for an account (#262). Once the service has refused it, it isn't
/// sent again by itself, also not at the next launch: a row of refused sign-ins could lock the account.
///
/// A password that iCloud Keychain brings after a refusal is known only by its item's date, which can't tell a new
/// password from the old one arriving late. So whichever comes first is sent once, and accepted, it ends the refusal.
/// Refused, nothing is sent until the user signs in on this device, not even the right password if it comes later.
///
/// Make one for each account and share it in the whole app, since it counts what is sent. Give it the store and keep
/// no other reference to that: the password comes out only in `signIn(with:)`.
public actor KeptPassword {
    /// How often the password is sent in one run of the app without an answer: once, and once more. The service may
    /// have refused it each time without the app hearing of it.
    static let sendsWithoutAnswer = 2

    private let store: any CredentialStore
    private let refusals: SignInRefusals
    private var unanswered = 0
    private var isSigningIn = false
    private var waiting: [CheckedContinuation<SignInAnswer?, Never>] = []
    /// Grows when the user signs in or out, so an answer about the account before isn't taken for this one's.
    private var generation = 0
    /// How many callers wait for the sign-in under way, for the tests.
    var callersWaiting: Int { waiting.count }

    public init(store: any CredentialStore, refusals: SignInRefusals) {
        self.store = store
        self.refusals = refusals
    }

    /// The kept account's email address, for showing who is signed in; nil without an account.
    public nonisolated var email: String? { store.load()?.email }

    /// Whether the service refused the kept password, so that only the user's sign-in helps. An app can say so at
    /// launch, before it asks the service for anything.
    public nonisolated var isRefused: Bool {
        guard let kept = store.loadKept() else { return false }
        return !refusals.allowsPassword(modified: kept.modified)
    }

    /// Signs in with the kept password, unless it may not be sent. One sign-in runs at a time: another caller waits
    /// for its answer, and returns without sending anything when it was accepted.
    ///
    /// - Parameter attempt: sends the credentials and says what the service answered. Whatever it throws counts as
    ///   sent without an answer, a cancellation too: load the sign-in page before, so a failure there doesn't count.
    ///   Only `PasswordNotSent` doesn't count.
    /// - Throws: `KeptPasswordError`; what `attempt` threw, or the reason in its `PasswordNotSent`; or
    ///   `CancellationError`, also when the user signed in or out meanwhile.
    public func signIn(with attempt: @Sendable (Credentials) async throws -> SignInAnswer) async throws {
        while isSigningIn {
            switch await answerUnderWay() {
            case .accepted?: return
            case .refused(let words)?: throw KeptPasswordError.refused(saying: words)
            case nil: continue
            }
        }
        try Task.checkCancellation()
        try await send(try sendableAccount(), with: attempt)
    }

    /// The user pressed a button that asks the service for something, such as Refresh. After too many sends without
    /// an answer, the password may then be sent once more. A refusal stays one.
    public func userAsked() {
        unanswered = min(unanswered, Self.sendsWithoutAnswer - 1)
    }

    /// Keeps the account the user just signed in with, after the service accepted it.
    public func keep(_ credentials: Credentials) throws {
        try store.save(credentials)
        startAnew()
    }

    /// Forgets the account, as when signing out.
    public func forget() throws {
        try store.delete()
        startAnew()
    }

    private func startAnew() {
        refusals.clear()
        unanswered = 0
        generation += 1
    }

    private func sendableAccount() throws -> KeptCredentials {
        guard let kept = store.loadKept(), kept.credentials.isComplete else { throw KeptPasswordError.noAccount }
        guard refusals.allowsPassword(modified: kept.modified) else { throw KeptPasswordError.refused(saying: "") }
        guard unanswered < Self.sendsWithoutAnswer else { throw KeptPasswordError.unanswered }
        return kept
    }

    private func send(
        _ kept: KeptCredentials, with attempt: @Sendable (Credentials) async throws -> SignInAnswer
    ) async throws {
        let started = generation
        let unansweredBefore = unanswered
        var answer: SignInAnswer?
        isSigningIn = true
        unanswered += 1
        defer { finish(with: answer) }
        let received: SignInAnswer
        do {
            received = try await attempt(kept.credentials)
        } catch let unsent as PasswordNotSent {
            // The user may have pressed a button or signed in meanwhile, which lowered the count already.
            unanswered = min(unanswered, unansweredBefore)
            throw unsent.reason
        }
        guard generation == started else { throw CancellationError() }
        answer = received
        unanswered = 0
        switch received {
        case .accepted:
            refusals.clear()
        case .refused(let words):
            refusals.recordRefusal(modified: kept.modified)
            throw KeptPasswordError.refused(saying: words)
        }
    }

    private func answerUnderWay() async -> SignInAnswer? {
        await withCheckedContinuation { waiting.append($0) }
    }

    private func finish(with answer: SignInAnswer?) {
        isSigningIn = false
        let callers = waiting
        waiting = []
        callers.forEach { $0.resume(returning: answer) }
    }
}
