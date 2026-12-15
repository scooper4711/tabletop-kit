import SwiftUI

/// One account in the account settings: whether the app is signed in and as whom, and the buttons to sign in, to
/// change the password and to sign out. Sign Out asks first.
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
            // The sheet and the dialog hang on this row, which is always there. On a `Section` they would go to
            // each of its rows: three sheets on one binding, which on iPad close the form a moment after it opens.
            LabeledContent(status.label, value: status.value)
                .modifier(prompts)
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

    private var prompts: AccountPrompts<Provider> {
        AccountPrompts(
            provider: provider, signsIn: $signsIn, asksSignOut: $asksSignOut, signOutProblem: $signOutProblem
        )
    }

    @ViewBuilder
    private func buttons(_ status: Status) -> some View {
        if status.isSignedIn {
            Button(status.changeTitle) { signsIn = true }
            Button("Sign Out…", role: .destructive) { asksSignOut = true }
        } else {
            Button("Sign In…") { signsIn = true }
        }
    }

    /// The words of an account's state row and its change button.
    struct Status: Equatable {
        let label: String
        let value: String
        let changeTitle: String
        let isSignedIn: Bool

        init(state: AccountState, kind: AccountKind) {
            isSignedIn = state.isSignedIn
            changeTitle = "Change \(kind.secretName)…"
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
/// an "Accounts…" item in its menu.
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

/// The account's sign-in sheet and its sign-out question, on one row of its section.
struct AccountPrompts<Provider: AccountProvider>: ViewModifier {
    let provider: Provider
    @Binding var signsIn: Bool
    @Binding var asksSignOut: Bool
    @Binding var signOutProblem: String?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $signsIn) {
                AccountSignInForm(provider: provider) { signOutProblem = nil }
            }
            .confirmationDialog(
                "Sign out of your \(provider.serviceName) account?", isPresented: $asksSignOut,
                titleVisibility: .visible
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
                signOutProblem = nil
            } catch {
                signOutProblem = error.localizedDescription
            }
        }
    }
}
