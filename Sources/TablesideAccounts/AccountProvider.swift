import Foundation

/// The app's side of one account: what the shared account views show, and how they sign in and out. The app's
/// model implements it, usually an `@Observable` class, so the views follow `state` as it changes.
@MainActor
public protocol AccountProvider: AnyObject {
    /// The service's name, as in "Paizo Library Account" and "Sign In to Paizo Library". Services that share a
    /// brand but not a password need names that tell them apart: "Paizo Library" (Paizo's store) and "Paizo
    /// Organized Play" (paizo.com's Organized Play pages), never just "Paizo".
    var serviceName: String { get }
    /// What signing in asks for.
    var kind: AccountKind { get }
    var state: AccountState { get }
    /// The email address the sign-in form starts with: the kept account's, or empty.
    var suggestedEmail: String { get }
    /// A line under the account's section, such as where the password is kept; nil for none.
    var footnote: String? { get }
    /// What the sign-out confirmation says signing out removes.
    var signOutMessage: String { get }

    /// Checks the credentials with the service and keeps them only when it accepts them. Throws an error whose
    /// description is the service's reason when it doesn't. Call `try Task.checkCancellation()` just before
    /// keeping them: the user may have canceled the form while the service answered.
    ///
    /// It may be called while signed in (Update Password…): an existing session must not be able to satisfy the
    /// check. Check the new credentials in a session of their own, or after dropping the old one, and leave the
    /// working session as it is unless the new credentials were accepted and kept.
    func signIn(_ credentials: Credentials) async throws
    /// Forgets the account. Throws when it can't, and the account stays as it is.
    func signOut() async throws
}

extension AccountProvider {
    public var kind: AccountKind { .emailAndPassword }
    public var suggestedEmail: String { "" }
    public var footnote: String? { nil }
    public var signOutMessage: String { "You can sign in again at any time." }

    /// "Paizo Library Account".
    public var accountName: String { "\(serviceName) Account" }
}

/// What signing in to a service asks for.
public enum AccountKind: Sendable, Equatable {
    /// An email address and a password.
    case emailAndPassword
    /// One key, such as DriveThruRPG's application key, with a link to where the user makes one. The key reaches
    /// `AccountProvider.signIn(_:)` as the password of credentials with an empty email.
    case key(name: String, link: AccountLink? = nil)

    /// The name of what the user types besides the email: "Password", or the key's name.
    public var secretName: String {
        switch self {
        case .emailAndPassword: "Password"
        case .key(let name, _): name
        }
    }

    var asksForEmail: Bool { self == .emailAndPassword }
}

/// A link shown with a key field, to the page where the user makes a key.
public struct AccountLink: Sendable, Equatable {
    public let title: String
    public let url: URL

    public init(title: String, url: URL) {
        self.title = title
        self.url = url
    }
}

/// Whether the app is signed in to the service.
public enum AccountState: Sendable, Equatable {
    case signedOut
    /// Signed in, as this email address; nil for an account with a key.
    case signedIn(email: String?)

    public var isSignedIn: Bool { self != .signedOut }
}
