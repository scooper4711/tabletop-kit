import Foundation
import TablesideShared
import Testing
@testable import TablesideAccounts
#if os(macOS)
import CoreGraphics
#endif

struct InMemoryCredentialStoreTests {
    @Test func keepsDeletesAndReplacesTheAccount() throws {
        let store = InMemoryCredentialStore()
        #expect(store.load() == nil)
        try store.save(Credentials(email: "gm@example.com", password: "first"))
        try store.save(Credentials(email: "gm@example.com", password: "second"))
        #expect(store.load()?.password == "second")
        try store.delete()
        #expect(store.load() == nil)
    }

    @Test func anAccountIsCompleteWithEmailAndPassword() {
        #expect(Credentials(email: "gm@example.com", password: "secret").isComplete)
        #expect(!Credentials(email: "gm@example.com", password: "").isComplete)
        #expect(!Credentials(email: "", password: "secret").isComplete)
    }

    @Test func aKeychainErrorNamesTheOperation() {
        let error = KeychainError(operation: "Saving the paizo.com password to the Keychain", status: errSecAuthFailed)
        #expect(error.errorDescription?.hasPrefix("Saving the paizo.com password to the Keychain failed: ") == true)
    }
}

#if os(macOS)
/// The real Keychain. The CI runner has no login session, so it has no login Keychain.
@Suite(.enabled(if: CGSessionCopyCurrentDictionary() != nil, "The login Keychain needs a desktop session"))
struct KeychainCredentialStoreTests {
    /// Its own server name, so the test never touches the user's paizo.com password.
    private let store = KeychainCredentialStore(server: "organized-play-tests.invalid")

    @Test func savesLoadsAndDeletesTheAccount() throws {
        defer { try? store.delete() }
        try store.delete()
        #expect(store.load() == nil)
        try store.save(Credentials(email: "gm@example.com", password: "first"))
        try store.save(Credentials(email: "gm@example.com", password: "second"))
        #expect(store.load() == Credentials(email: "gm@example.com", password: "second"))
        #expect(store.loadKept()?.modified != nil)
        try store.delete()
        #expect(store.load() == nil)
        try store.delete()
    }

    /// The date a refusal is remembered by comes from the Keychain and is compared with the one read back from the
    /// settings. If those differed, every refused password would be sent once more (#262).
    @Test func aRefusalStillHoldsWhenTheDateIsReadBack() throws {
        let store = KeychainCredentialStore(server: "refused-password-tests.invalid")
        let suite = "io.github.scooper4711.TabletopKit.refused-password-tests"
        defer {
            try? store.delete()
            UserDefaults.standard.removePersistentDomain(forName: suite)
        }
        try store.save(Credentials(email: "gm@example.com", password: "refused"))
        let refused = try #require(store.loadKept()?.modified)
        try refusals(in: suite).recordRefusal(modified: refused)

        #expect(try defaults(suite).object(forKey: "refusedSignIn") is Date)
        #expect(try !refusals(in: suite).allowsPassword(modified: #require(store.loadKept()?.modified)))
        #expect(try refusals(in: suite).allowsPassword(modified: refused.addingTimeInterval(1)))
    }

    private func refusals(in suite: String) throws -> SignInRefusals {
        SignInRefusals(storage: UserDefaultsStorage(try defaults(suite)), key: "refusedSignIn")
    }

    /// Made anew for each read, as at a launch.
    private func defaults(_ suite: String) throws -> UserDefaults {
        try #require(UserDefaults(suiteName: suite))
    }
}
#endif
