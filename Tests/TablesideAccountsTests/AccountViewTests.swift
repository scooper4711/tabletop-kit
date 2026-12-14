#if os(macOS)
import AppKit
import Foundation
import SwiftUI
import Testing
@testable import TablesideAccounts

/// The views laid out in a test host. Their buttons aren't pressed: SwiftUI builds no accessibility elements in a
/// test host. What they lay out is checked instead.
@MainActor
struct AccountViewTests {
    private func height(of view: some View) -> CGFloat {
        let hosted = NSHostingView(rootView: view.frame(width: 480))
        hosted.layoutSubtreeIfNeeded()
        return hosted.fittingSize.height
    }

    @Test func aSignedInAccountHasMoreToOfferThanASignedOutOne() async throws {
        let account = TestAccount()
        let signedOut = height(of: AccountsForm { AccountSection(provider: account) })
        try await account.signIn(Credentials(email: "gm@example.com", password: "right"))
        let signedIn = height(of: AccountsForm { AccountSection(provider: account) })
        #expect(signedOut > 0)
        #expect(signedIn > signedOut)
    }

    @Test func eachAccountIsASection() {
        let one = height(of: AccountsForm { AccountSection(provider: TestAccount()) })
        let two = height(of: AccountsForm {
            AccountSection(provider: TestAccount())
            AccountSection(provider: TestAccount(serviceName: "DriveThruRPG", kind: .key(name: "Application Key")))
        })
        #expect(two > one)
    }

    @Test func theSheetAndTheTabHoldTheForm() {
        #expect(height(of: AccountsSheet { AccountSection(provider: TestAccount()) }) > 0)
        #expect(height(of: AccountsSettingsTab { AccountSection(provider: TestAccount()) }) > 0)
    }

    @Test func theSignInFormAsksForAKeyAloneWhereTheServiceUsesOne() {
        let link = AccountLink(title: "Make a Key", url: URL(string: "https://example.com/keys")!)
        let password = height(of: AccountSignInForm(provider: TestAccount()))
        let key = height(of: AccountSignInForm(
            serviceName: "DriveThruRPG", kind: .key(name: "Application Key", link: link),
            footnote: "Kept in the Keychain.", signIn: { _ in }))
        #expect(password > 0)
        #expect(key > 0)
    }

    @Test func theAppsMessageIsShownAboveTheFieldsAlone() {
        let model = SignInFormModel(email: "gm@example.com")
        let plain = height(of: Form { SignInFields(model: model) })
        let asked = height(of: Form {
            SignInFields(model: model, message: "paizo.com asked to sign in again.", footnote: "Kept in the Keychain.")
        })
        #expect(asked > plain)
    }

    @Test func aProblemIsShownAboveTheFields() async {
        let model = SignInFormModel(email: "gm@example.com")
        let before = height(of: Form { SignInFields(model: model) })
        model.secret = "wrong"
        await model.submit(TestAccount().signIn)
        let after = height(of: Form { SignInFields(model: model) })
        #expect(after > before)
    }
}
#endif
