import SwiftUI

/// The one sign-in form for every account: an email address and a password, or a key. Shown as a sheet from the
/// account settings, or by an app where a call needs a sign-in that stands on its own. It stays open when the
/// service says no, with the service's reason, and closes itself when it says yes. Cancel stays available while
/// the service is asked, so never use it for one step of a run that must not be left half done (Turnkeeper's
/// report): show `SignInFields` in the run's own sheet instead.
public struct AccountSignInForm: View {
    let serviceName: String
    let submitTitle: String
    let footnote: String?
    let signIn: (Credentials) async throws -> Void
    let onSignedIn: () -> Void
    @State private var model: SignInFormModel
    @State private var attempt: Task<Void, Never>?
    @Environment(\.dismiss) private var dismiss

    /// - Parameters:
    ///   - serviceName: "Paizo Library", as in the title "Sign In to Paizo Library".
    ///   - submitTitle: The button that signs in.
    ///   - signIn: Checks the credentials with the service and keeps them; throws the service's reason.
    ///   - onSignedIn: Called once the service accepted them, before the form closes; never after Cancel or after
    ///     the form was swiped away. Present the form from a value of its own and leave closing it to the form:
    ///     a sheet that closes because the app's state turned signed in cancels the attempt first, and
    ///     `onSignedIn` is skipped.
    public init(
        serviceName: String, kind: AccountKind = .emailAndPassword, email: String = "",
        submitTitle: String = "Sign In", footnote: String? = nil,
        signIn: @escaping (Credentials) async throws -> Void, onSignedIn: @escaping () -> Void = {}
    ) {
        self.serviceName = serviceName
        self.submitTitle = submitTitle
        self.footnote = footnote
        self.signIn = signIn
        self.onSignedIn = onSignedIn
        _model = State(initialValue: SignInFormModel(kind: kind, email: email))
    }

    /// The form for an account's provider, signing in through it.
    public init(
        provider: some AccountProvider, submitTitle: String = "Sign In", onSignedIn: @escaping () -> Void = {}
    ) {
        self.init(serviceName: provider.serviceName, kind: provider.kind, email: provider.suggestedEmail,
                  submitTitle: submitTitle, footnote: provider.footnote, signIn: provider.signIn,
                  onSignedIn: onSignedIn)
    }

    public var body: some View {
        NavigationStack {
            Form {
                SignInFields(model: model, footnote: footnote, onSubmit: submit)
            }
            .formStyle(.grouped)
            .navigationTitle("Sign In to \(serviceName)")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .onDisappear { attempt?.cancel() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: cancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: submit) {
                        if model.isWorking { ProgressView().controlSize(.small) } else { Text(submitTitle) }
                    }
                    .disabled(!model.canSubmit)
                    .accessibilityLabel(submitTitle)
                }
            }
        }
        // The system's tint, whatever the app opened the form from: apps also open it alone (see `AccountsSheet`).
        .tint(nil)
    }

    private func submit() {
        guard model.canSubmit else { return }
        attempt = Task {
            guard await model.submit(signIn) else { return }
            onSignedIn()
            dismiss()
        }
    }

    private func cancel() {
        attempt?.cancel()
        dismiss()
    }
}

/// The sign-in form's fields alone, as a `Section`: the email and the password (or key), a message line above
/// them, the key's link and a footnote. It has no Cancel, no task and no dismissal of its own, so an app can put it
/// in a sheet whose closing it controls, where signing in is one step of a larger run (Turnkeeper's report). The
/// app's own submit button reads `model.credentials` and `model.isComplete`. The fields turn themselves off only
/// while `model.submit` runs, which such an app doesn't call: it turns them off itself while its run works.
public struct SignInFields: View {
    @Bindable var model: SignInFormModel
    let message: String?
    let footnote: String?
    let onSubmit: () -> Void

    /// - Parameters:
    ///   - message: What the header says, such as the service's reason for asking again; nil shows the model's
    ///     `problem`, if any.
    ///   - onSubmit: Called when the user presses Return in the password field.
    public init(
        model: SignInFormModel, message: String? = nil, footnote: String? = nil, onSubmit: @escaping () -> Void = {}
    ) {
        self.model = model
        self.message = message
        self.footnote = footnote
        self.onSubmit = onSubmit
    }

    public var body: some View {
        Section {
            if model.kind.asksForEmail {
                TextField("Email Address", text: $model.email)
                    .textContentType(.username)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    #endif
            }
            SecureField(model.kind.secretName, text: $model.secret)
                .textContentType(model.kind.asksForEmail ? .password : nil)
                .onSubmit(onSubmit)
            if case .key(_, let link?) = model.kind {
                Link(link.title, destination: link.url)
            }
        } header: {
            if let shown = message ?? model.problem {
                Label(shown, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .textCase(nil)
            }
        } footer: {
            if let footnote { Text(footnote) }
        }
        .disabled(model.isWorking)
    }
}
