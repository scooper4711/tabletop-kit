import Foundation
import Observation
@testable import TablesideAccounts

/// The service's answer to a sign-in, in a test.
struct ServiceRefusal: LocalizedError {
    let reason: String
    var errorDescription: String? { reason }
}

/// An account kept in memory, which accepts one password and can be told to fail signing out.
@MainActor
@Observable
final class TestAccount: AccountProvider {
    let serviceName: String
    let kind: AccountKind
    let accepted: String
    var signOutFailure: ServiceRefusal?
    private(set) var signIns: [Credentials] = []
    private let store = InMemoryCredentialStore()

    init(serviceName: String = "Paizo Library", kind: AccountKind = .emailAndPassword, accepted: String = "right") {
        self.serviceName = serviceName
        self.kind = kind
        self.accepted = accepted
    }

    var state: AccountState {
        guard let kept = store.load() else { return .signedOut }
        return .signedIn(email: kind == .emailAndPassword ? kept.email : nil)
    }

    var suggestedEmail: String { store.load()?.email ?? "" }

    func signIn(_ credentials: Credentials) async throws {
        signIns.append(credentials)
        guard credentials.password == accepted else {
            throw ServiceRefusal(reason: "\(serviceName) didn't accept the email address and password.")
        }
        try store.save(credentials)
    }

    func signOut() async throws {
        if let signOutFailure { throw signOutFailure }
        try store.delete()
    }
}
