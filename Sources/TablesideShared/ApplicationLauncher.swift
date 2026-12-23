import Foundation
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

/// What the Scrollkeeper bridge needs from the system to work with another app. The Mac apps use
/// `WorkspaceLauncher`, the iPad and iPhone apps `PadLauncher`; tests use a fake.
@MainActor
public protocol ApplicationLauncher {
    /// Whether Scrollkeeper here answers requests from other apps in the background and reports how they go. Only
    /// the Mac's does; on the iPad a request brings Scrollkeeper forward to download the title, and the app reads
    /// the shared library for the rest.
    var takesRequests: Bool { get }
    func isInstalled(_ bundleIdentifier: String) -> Bool
    /// Opens the URL without bringing its app to the front.
    func openInBackground(_ url: URL)
    /// Opens the URL, bringing its app to the front.
    func openInForeground(_ url: URL)
    func launch(_ bundleIdentifier: String)
}

extension ApplicationLauncher {
    public var takesRequests: Bool { true }

    /// A launcher that can't open a link in the foreground brings Scrollkeeper forward without it.
    public func openInForeground(_: URL) {
        launch(ScrollkeeperBridge.bundleIdentifier)
    }
}

#if os(macOS)
/// The Mac's side of `ApplicationLauncher`.
public struct WorkspaceLauncher: ApplicationLauncher {
    public init() {}

    public func isInstalled(_ bundleIdentifier: String) -> Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) != nil
    }

    /// Whether anything installed opens the link, such as a Pawn Shop that takes `PawnSheetRequest.probeURL`.
    public func canOpen(_ url: URL) -> Bool {
        NSWorkspace.shared.urlForApplication(toOpen: url) != nil
    }

    public func openInBackground(_ url: URL) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.open(url, configuration: configuration)
    }

    public func openInForeground(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    public func launch(_ bundleIdentifier: String) {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: .init())
    }
}
#endif

#if os(iOS)
/// The iPad's and iPhone's side of `ApplicationLauncher`. Scrollkeeper there takes no requests in the background: the
/// app reads its shared library, and brings it forward with a title's download link to download it. The app's
/// Info.plist lists `scrollkeeper` under `LSApplicationQueriesSchemes`.
public struct PadLauncher: ApplicationLauncher {
    // A literal URL that is known to parse.
    // swiftlint:disable:next force_unwrapping
    private static let scrollkeeperURL = URL(string: "scrollkeeper://")!

    private let scrollkeeperFolder: URL?

    /// - Parameter scrollkeeperFolder: Scrollkeeper's folder in the App Group, which it makes on its first launch.
    public init(scrollkeeperFolder: URL? = ToolkitGroup.scrollkeeperFolder()) {
        self.scrollkeeperFolder = scrollkeeperFolder
    }

    public var takesRequests: Bool { false }

    /// True when Scrollkeeper's link opens something, or else when its folder is there: a Scrollkeeper from before it
    /// registered the link.
    public func isInstalled(_: String) -> Bool {
        if UIApplication.shared.canOpenURL(Self.scrollkeeperURL) { return true }
        guard let scrollkeeperFolder else { return false }
        return FileManager.default.fileExists(atPath: scrollkeeperFolder.path)
    }

    /// Does nothing: nothing is asked of Scrollkeeper in the background here (`takesRequests`).
    public func openInBackground(_: URL) {}

    public func openInForeground(_ url: URL) {
        UIApplication.shared.open(url)
    }

    public func launch(_: String) {
        UIApplication.shared.open(Self.scrollkeeperURL)
    }
}
#endif
