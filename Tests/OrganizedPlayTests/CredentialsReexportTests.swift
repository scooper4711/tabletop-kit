import OrganizedPlay
import Testing

/// The credentials moved to TablesideAccounts (tabletop-kit#190). Apps that import only OrganizedPlay must still
/// find them: this file imports nothing else.
struct CredentialsReexportTests {
    @Test func theCredentialsAreStillThereThroughOrganizedPlay() throws {
        let store: any CredentialStore = InMemoryCredentialStore()
        try store.save(Credentials(email: "gm@example.com", password: "secret"))
        #expect(store.load()?.email == "gm@example.com")
        let keychain: any CredentialStore = KeychainCredentialStore(server: "example.com")
        #expect(type(of: keychain) == KeychainCredentialStore.self)
    }
}
