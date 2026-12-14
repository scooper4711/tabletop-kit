import Foundation
import Observation

/// The sign-in form's state: what was typed, whether the service is being asked, and why it said no.
@MainActor
@Observable
public final class SignInFormModel {
    public let kind: AccountKind
    public var email: String
    /// The password, or the key.
    public var secret = ""
    /// True while the service checks the credentials.
    public private(set) var isWorking = false
    /// Why the last try failed, in the service's words; nil before a try and after one that worked.
    public private(set) var problem: String?

    public init(kind: AccountKind = .emailAndPassword, email: String = "") {
        self.kind = kind
        self.email = email
    }

    /// The credentials typed, the email without spaces around it; a key account's email is empty.
    public var credentials: Credentials {
        let email = kind.asksForEmail ? email.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        return Credentials(email: email, password: secret)
    }

    /// Whether every field has something in it.
    public var isComplete: Bool {
        kind.asksForEmail ? credentials.isComplete : !secret.isEmpty
    }

    /// Whether Sign In can be pressed.
    public var canSubmit: Bool { isComplete && !isWorking }

    /// Asks the service through `signIn`. True when it accepted the credentials, which clears the password
    /// field; false when it didn't, keeping its reason in `problem`. A cancelled try leaves no reason.
    @discardableResult
    public func submit(_ signIn: (Credentials) async throws -> Void) async -> Bool {
        guard canSubmit else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            try await signIn(credentials)
            secret = ""
            problem = nil
            return true
        } catch is CancellationError {
            problem = nil
            return false
        } catch {
            problem = error.localizedDescription
            return false
        }
    }
}
