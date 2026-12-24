import Foundation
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
}
#endif
