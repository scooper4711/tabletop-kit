import Foundation
import Testing
@testable import TablesideAccounts

@MainActor
struct SignInFormModelTests {
    @Test func signInWaitsForEveryField() {
        let model = SignInFormModel(email: "  ")
        model.secret = "right"
        #expect(!model.canSubmit)
        model.email = "gm@example.com"
        #expect(model.canSubmit)
        model.secret = ""
        #expect(!model.canSubmit)
    }

    @Test func theEmailIsSentWithoutSpacesAroundIt() async {
        let account = TestAccount()
        let model = SignInFormModel(email: " gm@example.com\n")
        model.secret = "right"
        #expect(await model.submit(account.signIn))
        #expect(account.signIns == [Credentials(email: "gm@example.com", password: "right")])
        #expect(account.state == .signedIn(email: "gm@example.com"))
    }

    @Test func anAcceptedPasswordIsClearedFromTheForm() async {
        let model = SignInFormModel(email: "gm@example.com")
        model.secret = "right"
        #expect(await model.submit(TestAccount().signIn))
        #expect(model.secret.isEmpty)
        #expect(model.problem == nil)
        #expect(!model.isWorking)
    }

    @Test func aRejectedPasswordKeepsTheFormWithTheServicesReason() async {
        let account = TestAccount()
        let model = SignInFormModel(email: "gm@example.com")
        model.secret = "wrong"
        #expect(!(await model.submit(account.signIn)))
        #expect(model.problem == "Paizo Library didn't accept the email address and password.")
        #expect(model.secret == "wrong")
        #expect(account.state == .signedOut)

        model.secret = "right"
        #expect(await model.submit(account.signIn))
        #expect(model.problem == nil)
    }

    @Test func aCancelledSignInGivesNoReason() async {
        let model = SignInFormModel(email: "gm@example.com")
        model.secret = "right"
        #expect(!(await model.submit { _ in throw CancellationError() }))
        #expect(model.problem == nil)
    }

    @Test func aSignInCanceledWhileTheServiceAnsweredIsNotASuccess() async {
        let account = TestAccount()
        let model = SignInFormModel(email: "gm@example.com")
        model.secret = "right"
        // The service accepts, but the user canceled meanwhile: what follows a sign-in must not run.
        // In a task of its own, so only the attempt is cancelled, not the test.
        let accepted = await Task {
            await model.submit { credentials in
                withUnsafeCurrentTask { $0?.cancel() }
                try await account.signIn(credentials)
            }
        }.value
        #expect(!accepted)
        #expect(model.problem == nil)
        #expect(model.secret == "right")
    }

    @Test func aCancelledURLSessionCallGivesNoReason() async {
        let model = SignInFormModel(email: "gm@example.com")
        model.secret = "right"
        let accepted = await Task {
            await model.submit { _ in
                withUnsafeCurrentTask { $0?.cancel() }
                throw URLError(.cancelled)
            }
        }.value
        #expect(!accepted)
        #expect(model.problem == nil)
    }

    @Test func anIncompleteFormAsksNothing() async {
        let account = TestAccount()
        #expect(!(await SignInFormModel(email: "gm@example.com").submit(account.signIn)))
        #expect(account.signIns.isEmpty)
    }

    @Test func aKeyAccountSendsTheKeyAlone() async {
        let account = TestAccount(serviceName: "DriveThruRPG", kind: .key(name: "Application Key"), accepted: "k3y")
        let model = SignInFormModel(kind: account.kind, email: "ignored@example.com")
        #expect(!model.canSubmit)
        model.secret = "k3y"
        #expect(model.canSubmit)
        #expect(await model.submit(account.signIn))
        #expect(account.signIns == [Credentials(email: "", password: "k3y")])
        #expect(account.state == .signedIn(email: nil))
    }
}

@MainActor
struct AccountStatusTests {
    typealias Status = AccountSection<TestAccount>.Status

    @Test func signedOutOffersSignIn() {
        let status = Status(state: .signedOut, kind: .emailAndPassword)
        #expect(status.label == "Not signed in")
        #expect(!status.isSignedIn)
    }

    @Test func signedInShowsTheEmailAndUpdatePassword() {
        let status = Status(state: .signedIn(email: "gm@example.com"), kind: .emailAndPassword)
        #expect(status.label == "Signed in as")
        #expect(status.value == "gm@example.com")
        #expect(status.updateTitle == "Update Password…")
        #expect(status.isSignedIn)
    }

    @Test func aKeyAccountIsSignedInWithItsKey() {
        let status = Status(state: .signedIn(email: nil), kind: .key(name: "Application Key"))
        #expect(status.label == "Signed in with an application key")
        #expect(status.updateTitle == "Update Application Key…")
        #expect(Status(state: .signedIn(email: nil), kind: .key(name: "Token")).label == "Signed in with a token")
    }

    @Test func theProviderDefaultsNameTheAccount() {
        let account = TestAccount(serviceName: "DriveThruRPG")
        #expect(account.accountName == "DriveThruRPG Account")
        #expect(account.footnote == nil)
        #expect(account.signOutMessage == "You can sign in again at any time.")
        #expect(AccountKind.emailAndPassword.secretName == "Password")
    }
}
