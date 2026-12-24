import SwiftUI

/// One account in the account settings: whether the app is signed in and as whom, and the buttons to sign in, to
/// update the password kept here and to sign out. Sign Out asks first.
public struct AccountSection<Provider: AccountProvider>: View {
    let provider: Provider
    @State private var signsIn = false
    @State private var asksSignOut = false
    @State private var signOutProblem: String?

    public init(provider: Provider) {
        self.provider = provider
    }

    public var body: some View {
        let status = Status(state: provider.state, kind: provider.kind)
        Section {
            // The sheet hangs on this row, which is always there. On a `Section` it would go to each of its rows:
            // three sheets on one binding, which on iPad close the form a moment after it opens.
            LabeledContent(status.label, value: status.value)
                .sheet(isPresented: $signsIn) {
                    // No `onSignedIn`: the form closes itself with nothing else changing (#198). A sign-out problem
                    // is cleared as the form opens instead.
                    AccountSignInForm(provider: provider)
                }
            if let signOutProblem {
                Label(signOutProblem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
            buttons(status)
        } header: {
            Text(provider.accountName)
        } footer: {
            if let footnote = provider.footnote { Text(footnote) }
        }
    }

    @ViewBuilder
    private func buttons(_ status: Status) -> some View {
        if status.isSignedIn {
            Button(status.updateTitle, action: openSignIn)
            // The question hangs on its own button, so on iPad it points at the button the user tapped.
            Button("Sign Out…", role: .destructive) { asksSignOut = true }
                .modifier(SignOutQuestion(provider: provider, isAsked: $asksSignOut, problem: $signOutProblem))
        } else {
            Button("Sign In…", action: openSignIn)
        }
    }

    private func openSignIn() {
        signOutProblem = nil
        signsIn = true
    }

    /// The words of an account's state row and its update button. "Update", not "Change": the button takes in a
    /// password already changed elsewhere, such as on the service's website; it doesn't change it there (Stephen).
    struct Status: Equatable {
        let label: String
        let value: String
        let updateTitle: String
        let isSignedIn: Bool

        init(state: AccountState, kind: AccountKind) {
            isSignedIn = state.isSignedIn
            updateTitle = "Update \(kind.secretName)…"
            switch state {
            case .signedOut:
                label = "Not signed in"
                value = ""
            case .signedIn(let email?):
                label = "Signed in as"
                value = email
            case .signedIn(nil):
                label = "Signed in with \(Self.article(for: kind.secretName)) \(kind.secretName.lowercased())"
                value = ""
            }
        }

        /// "a" or "an", for the key's name.
        private static func article(for name: String) -> String {
            guard let first = name.lowercased().first else { return "a" }
            return "aeiou".contains(first) ? "an" : "a"
        }
    }
}

/// Every account the app signs in to, one section each: the content of the Mac's Accounts settings tab and of
/// the Accounts sheet on iPad and iPhone.
public struct AccountsForm<Content: View>: View {
    let content: Content

    /// The sections, usually one `AccountSection` per account.
    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Form { content }
            .formStyle(.grouped)
    }
}

/// The accounts on iPad and iPhone: `AccountsForm` in a sheet titled "Accounts", with Done. The app opens it from
/// an "Accounts…" item in its menu. It resets any inherited tint to the app's accent color.
public struct AccountsSheet<Content: View>: View {
    let content: Content
    @Environment(\.dismiss) private var dismiss

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        NavigationStack {
            AccountsForm { content }
                .navigationTitle("Accounts")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        // The system's tint: a sheet attached to a toolbar item inherits a painted bar's light one, which left Done and
        // Update Password… white on white on an iPhone (chronicle-keeper#166, #207).
        .tint(nil)
    }
}

/// The accounts on the Mac: `AccountsForm` as the Settings window's Accounts tab.
public struct AccountsSettingsTab<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        AccountsForm { content }
            .tabItem { Label("Accounts", systemImage: "person.crop.circle") }
    }
}

/// The question before signing out of an account, and the sign-out itself.
struct SignOutQuestion<Provider: AccountProvider>: ViewModifier {
    let provider: Provider
    @Binding var isAsked: Bool
    @Binding var problem: String?

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                "Sign out of your \(provider.serviceName) account?", isPresented: $isAsked, titleVisibility: .visible
            ) {
                Button("Sign Out", role: .destructive, action: signOut)
                Button("Cancel", role: .cancel) { /* The dialog closes by itself. */ }
            } message: {
                Text(provider.signOutMessage)
            }
    }

    private func signOut() {
        Task {
            do {
                try await provider.signOut()
                problem = nil
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}
