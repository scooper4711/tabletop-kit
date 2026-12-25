import Foundation
import TablesideAccountsTestSupport
import TablesideShared
import Testing
@testable import TablesideAccounts

/// A password the service refused is never sent again by itself (#262).
struct KeptPasswordTests {
    private let account = Credentials(email: "player@example.com", password: "old password")
    private let settings = InMemorySettingsStorage()
    private let key = "refusedSignIn"

    /// What a launch makes: a new fence over the same stored account and settings.
    private func launched(_ store: any CredentialStore) -> KeptPassword {
        KeptPassword(store: store, refusals: SignInRefusals(storage: settings, key: key))
    }

    private func signIn(_ password: KeptPassword, to service: CountingService) async throws {
        try await password.signIn { try await service.signIn($0) }
    }

    // MARK: - Refusals

    @Test(arguments: [true, false])
    func aRefusedPasswordIsSentOnceInAllLaunches(hasDate: Bool) async throws {
        let store: any CredentialStore = hasDate ? DatedCredentialStore(account) : InMemoryCredentialStore(account)
        let service = CountingService(.refuses)
        let sent = await signInsPerLaunch(counted: { await service.signIns }, launch: {
            let password = launched(store)
            for _ in 0..<3 { try? await signIn(password, to: service) }
        })
        #expect(sent == [1, 0, 0])
        #expect(launched(store).isRefused)
    }

    @Test func aRefusalSaysTheServicesWordsAndLaterThatItWasRefused() async throws {
        let password = launched(DatedCredentialStore(account))
        let service = CountingService(.refuses)
        let words = "That email address and password combination is not valid."
        await #expect(throws: KeptPasswordError.refused(saying: words)) { try await signIn(password, to: service) }
        await #expect(throws: KeptPasswordError.refused(saying: "")) { try await signIn(password, to: service) }
    }

    @Test func aButtonDoesNotSendARefusedPassword() async throws {
        let password = launched(DatedCredentialStore(account))
        let service = CountingService(.refuses)
        try? await signIn(password, to: service)
        await password.userAsked()
        try? await signIn(password, to: service)
        #expect(await service.signIns == 1)
    }

    /// A password that iCloud Keychain brought gets one try, however often its item changes after that.
    @Test func aNewDateBuysOneTry() async throws {
        let store = DatedCredentialStore(account)
        let service = CountingService(.refuses)
        for _ in 0..<5 {
            try? await signIn(launched(store), to: service)
            store.save(account)
        }
        #expect(await service.signIns == 2)
    }

    @Test func aNewPasswordFromAnotherDeviceWorks() async throws {
        let store = DatedCredentialStore(account)
        let service = CountingService(.refuses)
        try? await signIn(launched(store), to: service)
        store.save(Credentials(email: account.email, password: "new password"))
        await service.change(to: .accepts)
        #expect(!launched(store).isRefused)
        try await signIn(launched(store), to: service)
        #expect(settings.object(forKey: key) == nil)
    }

    /// The old password arriving late uses up the one try, since only the date tells: the right one that comes after it
    /// waits for the user.
    @Test func theOldPasswordArrivingLateIsSentOnceAndEndsTheTries() async throws {
        let store = DatedCredentialStore(account)
        let service = CountingService(.refuses)
        try? await signIn(launched(store), to: service)
        store.save(account)
        try? await signIn(launched(store), to: service)

        let new = Credentials(email: account.email, password: "new password")
        store.save(new)
        await service.change(to: .accepts)
        let password = launched(store)
        await #expect(throws: KeptPasswordError.refused(saying: "")) { try await signIn(password, to: service) }
        #expect(await service.signIns == 2)

        try await password.keep(new)
        try await signIn(password, to: service)
    }

    @Test(arguments: [true, false])
    func signingInOrOutEndsARefusal(signsIn: Bool) async throws {
        let store = InMemoryCredentialStore(account)
        let password = launched(store)
        try? await signIn(password, to: CountingService(.refuses))
        if signsIn { try await password.keep(account) } else { try await password.forget() }
        #expect(!password.isRefused)
        #expect(password.email == (signsIn ? account.email : nil))
    }

    /// Scrollkeeper keeps a yes or no; it is read as it is.
    @Test func aStoredYesIsARefusalAndANoIsNot() {
        let store = DatedCredentialStore(account)
        settings.set(true, forKey: key)
        #expect(launched(store).isRefused)
        settings.set(false, forKey: key)
        #expect(!launched(store).isRefused)
        settings.set("something else", forKey: key)
        #expect(launched(store).isRefused)
    }

    @Test func nothingOfThePasswordIsStored() async throws {
        try? await signIn(launched(DatedCredentialStore(account)), to: CountingService(.refuses))
        #expect(settings.object(forKey: key) is Date)
    }

    // MARK: - Lost answers

    /// The sign-in's own retry and the page's retry around it don't add up to four.
    @Test func aLostAnswerIsSentTwiceWhateverRetriesIt() async throws {
        let password = launched(DatedCredentialStore(account))
        let service = CountingService(.losesAnswer)
        for _ in 0..<3 { // the page
            for _ in 0..<2 { try? await signIn(password, to: service) } // the sign-in
        }
        #expect(await service.signIns == 2)
        await #expect(throws: KeptPasswordError.unanswered) { try await signIn(password, to: service) }
    }

    @Test func aButtonMaySendOnceMoreAfterLostAnswers() async throws {
        let password = launched(DatedCredentialStore(account))
        let service = CountingService(.losesAnswer)
        for _ in 0..<3 { try? await signIn(password, to: service) }
        await password.userAsked()
        for _ in 0..<3 { try? await signIn(password, to: service) }
        #expect(await service.signIns == 3)
    }

    @Test func aLostAnswerIsForgottenAtTheNextLaunch() async throws {
        let store = DatedCredentialStore(account)
        let service = CountingService(.losesAnswer)
        for _ in 0..<3 { try? await signIn(launched(store), to: service) }
        #expect(settings.object(forKey: key) == nil)
        await service.change(to: .accepts)
        try await signIn(launched(store), to: service)
    }

    @Test func anAnswerStartsTheCountAnew() async throws {
        let password = launched(DatedCredentialStore(account))
        let service = CountingService(.losesAnswer)
        try? await signIn(password, to: service)
        await service.change(to: .accepts)
        try await signIn(password, to: service)
        await service.change(to: .losesAnswer)
        for _ in 0..<3 { try? await signIn(password, to: service) }
        #expect(await service.signIns == 4)
    }

    @Test func aCancelAfterTheRequestLeftCountsAsSent() async throws {
        let password = launched(DatedCredentialStore(account))
        for _ in 0..<2 {
            await #expect(throws: CancellationError.self) {
                try await password.signIn { _ in throw CancellationError() }
            }
        }
        await #expect(throws: KeptPasswordError.unanswered) { try await password.signIn { _ in .accepted } }
    }

    // MARK: - Not sent (#295)

    private func failUnsent(_ password: KeptPassword) async {
        await #expect(throws: URLError(.notConnectedToInternet)) {
            try await password.signIn { _ in throw PasswordNotSent(because: URLError(.notConnectedToInternet)) }
        }
    }

    @Test func aPasswordThatNeverLeftTheDeviceIsNotCounted() async throws {
        let password = launched(DatedCredentialStore(account))
        for _ in 0..<3 { await failUnsent(password) }
        let service = CountingService(.accepts)
        try await signIn(password, to: service)
        #expect(await service.signIns == 1)
    }

    /// The kit doesn't guess from the error: without `PasswordNotSent`, each of these may have come after the send.
    @Test(arguments: [URLError.Code.timedOut, .networkConnectionLost, .notConnectedToInternet])
    func anErrorByItselfCountsAsSent(code: URLError.Code) async throws {
        let password = launched(DatedCredentialStore(account))
        for _ in 0..<2 {
            await #expect(throws: URLError(code)) { try await password.signIn { _ in throw URLError(code) } }
        }
        await #expect(throws: KeptPasswordError.unanswered) { try await password.signIn { _ in .accepted } }
    }

    @Test func anUnsentPasswordKeepsTheLostAnswersCounted() async throws {
        let password = launched(DatedCredentialStore(account))
        let service = CountingService(.losesAnswer)
        try? await signIn(password, to: service)
        await failUnsent(password)
        for _ in 0..<3 { try? await signIn(password, to: service) }
        #expect(await service.signIns == 2)
    }

    @Test func aButtonDuringAnUnsentTryAddsNoSend() async throws {
        let password = launched(DatedCredentialStore(account))
        let service = CountingService(.losesAnswer)
        try? await signIn(password, to: service)
        try? await password.signIn { _ in
            await password.userAsked()
            throw PasswordNotSent(because: URLError(.notConnectedToInternet))
        }
        for _ in 0..<3 { try? await signIn(password, to: service) }
        #expect(await service.signIns == 2)
    }

    // MARK: - Two at once

    /// The service answers only once the other four wait in the fence, so all five are there at once on any machine.
    /// The time limit is for a fence that lets them through: then nobody waits.
    @Test(.timeLimit(.minutes(1)), arguments: [CountingService.Behavior.refuses, .accepts])
    func callersAtOnceShareOneSignIn(behavior: CountingService.Behavior) async throws {
        let password = launched(DatedCredentialStore(account))
        let service = CountingService(behavior)
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<5 {
                group.addTask {
                    try? await password.signIn { credentials in
                        while await password.callersWaiting < 4 { try await Task.sleep(for: .milliseconds(1)) }
                        return try await service.signIn(credentials)
                    }
                }
            }
        }
        #expect(await service.signIns == 1)
    }

    @Test func callersAtOnceSendALostAnswerTwice() async throws {
        let password = launched(DatedCredentialStore(account))
        let service = CountingService(.losesAnswer)
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<5 { group.addTask { try? await signIn(password, to: service) } }
        }
        #expect(await service.signIns == 2)
    }

    /// The user signs in anew while the old password's answer is on its way: the refusal was the old one's.
    @Test func aLateRefusalOfTheOldPasswordIsDropped() async throws {
        let password = launched(DatedCredentialStore(account))
        let new = Credentials(email: account.email, password: "new password")
        await #expect(throws: CancellationError.self) {
            try await password.signIn { _ in
                try await password.keep(new)
                return .refused(saying: "")
            }
        }
        #expect(!password.isRefused)
    }

    @Test func withoutAnAccountNothingIsSent() async throws {
        let service = CountingService(.accepts)
        await #expect(throws: KeptPasswordError.noAccount) {
            try await signIn(launched(InMemoryCredentialStore()), to: service)
        }
        #expect(await service.signIns == 0)
    }

    @Test func eachFailureSaysWhatToDo() {
        let failures: [KeptPasswordError] = [
            .noAccount, .refused(saying: ""), .refused(saying: "No such account."), .unanswered
        ]
        let texts = failures.compactMap(\.errorDescription)
        #expect(texts.count == 4)
        #expect(texts[1].contains("Update your password under Accounts"))
        #expect(texts[2].contains("“No such account.”"))
    }
}
