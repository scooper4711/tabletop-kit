import Foundation

/// Which build of the app this is, in words a tester can copy into a report (#280).
enum AppVersion {
    /// "Version 1.5.0 (627)" for the bundle's version and build; nil when it names no version, as in a test.
    static func text(of bundle: Bundle) -> String? {
        text(version: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
             build: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
    }

    static func text(version: String?, build: String?) -> String? {
        guard let version, !version.isEmpty else { return nil }
        guard let build, !build.isEmpty else { return "Version \(version)" }
        return "Version \(version) (\(build))"
    }
}
