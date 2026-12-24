import SwiftUI

/// The About screen as a form, for a sheet on the iPad: what the app is and which version,
/// Paizo's notices, credits and links.
public struct AboutView: View {
    private let info: AboutInfo
    /// The app's version in words; nil in a bundle without one.
    private let version: String?

    public init(info: AboutInfo) {
        self.init(info: info, version: AppVersion.text(of: .main))
    }

    init(info: AboutInfo, version: String?) {
        self.info = info
        self.version = version
    }

    public var body: some View {
        Form {
            Section {
                Text(info.tagline)
                if let version {
                    Text(version)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("aboutVersion")
                }
                notice(info.communityUseNotice)
                notice(AboutInfo.trademarkNotice)
            }
            if !info.credits.isEmpty {
                Section("Credits") {
                    ForEach(info.credits, id: \.self, content: notice)
                }
            }
            if !info.licenses.isEmpty {
                Section("Licenses") {
                    ForEach(info.licenses, id: \.self) { license in
                        NavigationLink(license.title) { LicensePage(license: license) }
                    }
                }
            }
            Section("Links") {
                Link("Paizo's Community Use Policy", destination: AboutInfo.policyURL)
                Link("paizo.com", destination: AboutInfo.paizoURL)
                Link("Contact the Author", destination: info.contactURL)
                if let privacyURL = info.privacyURL { Link("Privacy Policy", destination: privacyURL) }
            }
        }
        .navigationTitle("About \(info.appName)")
    }

    private func notice(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The About screen in a sheet with a Done button. It resets any inherited tint to the app's accent color.
public struct AboutSheet: View {
    private let info: AboutInfo
    @Environment(\.dismiss) private var dismiss

    public init(info: AboutInfo) {
        self.info = info
    }

    public var body: some View {
        NavigationStack {
            AboutView(info: info)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
        }
        // The system's tint: a sheet attached to a toolbar item inherits a painted bar's light one (#207).
        .tint(nil)
    }
}

/// One license's full text, scrolling.
struct LicensePage: View {
    let license: LicenseText

    var body: some View {
        ScrollView {
            Text(license.text)
                .font(.footnote)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle(license.title)
    }
}
