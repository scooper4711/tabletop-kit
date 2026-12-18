import Foundation

/// The suite's User-Agent: the app's name and version, then the suite and its website, so an outside service can
/// tell which app is calling and where to read about it. Nothing about the device, an account or a person.
/// The same value serves a request's `User-Agent` header and a web view's `applicationNameForUserAgent`, which appends
/// it to the browser's own (tabletop-kit#175).
public enum TablesideUserAgent {
    public static let website = "https://www.tablesidetoolkit.com"

    /// "Turnkeeper/1.4 (Tableside Toolkit; +https://www.tablesidetoolkit.com)". `app` is a product token, without
    /// spaces: "PawnShop".
    public static func value(app: String, version: String) -> String {
        "\(app)/\(version) (Tableside Toolkit; +\(website))"
    }

    /// The value for the running app, with the marketing version from its bundle, or "0" where there is none, as in
    /// a test host.
    public static func forRunningApp(named app: String, bundle: Bundle = .main) -> String {
        value(app: app, version: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0")
    }
}
