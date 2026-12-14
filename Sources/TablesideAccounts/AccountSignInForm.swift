import SwiftUI

/// The one sign-in form for every account: an email address and a password, or a key. Shown as a sheet from the
/// account settings, or by an app where a call needs a sign-in, with its own button title ("Sign In and Submit").
/// It stays open when the service says no, with the service's reason, and closes itself when it says yes.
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
    ///     the form was swiped away.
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
                SignInFields(model: model, footnote: footnote, submit: submit)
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

/// The form's fields, the service's reason for saying no, and the footnote.
struct SignInFields: View {
    @Bindable var model: SignInFormModel
    let footnote: String?
    let submit: () -> Void

    var body: some View {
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
                .onSubmit(submit)
            if case .key(_, let link?) = model.kind {
                Link(link.title, destination: link.url)
            }
        } header: {
            if let problem = model.problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .textCase(nil)
            }
        } footer: {
            if let footnote { Text(footnote) }
        }
        .disabled(model.isWorking)
    }
}
