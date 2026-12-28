import CloudKit
import Foundation
import SharedLibraries

/// Starting to sync in an app. Unit tests can't reach this: a container without the entitlement stops the process.
extension LibrarySync {
    /// The `Info.plist` key that names the suite's iCloud container, in builds with the entitlements only (R6.1).
    public static let containerKey = "TablesideSyncContainer"

    /// The container this build names; empty in a build without the entitlements.
    public static var bundleContainer: String {
        Bundle.main.object(forInfoDictionaryKey: containerKey) as? String ?? ""
    }

    /// Starts syncing the shared library of `app` (in `fallback` for an app outside the App Group), with the
    /// handlers of the app's own zones on the same engine. Nil when the build names no container or iCloud isn't
    /// available: the app then works on this device only (R2.4), and `SyncStatus.withoutSync` says which it is.
    public static func start(app: TablesideApp, fallback: URL, containerIdentifier: String = bundleContainer,
                             handlers: [any SyncZoneHandler] = []) async -> LibrarySync? {
        guard let container = await SyncContainer(identifier: containerIdentifier),
              let folder = try? SharedLibrary.standard(app: app, fallback: fallback).folder,
              let sync = try? LibrarySync(folder: folder, app: app,
                                          pictureStore: CloudPictureStore(database: container.database))
        else { return nil }
        await sync.prepare()
        let engine = SyncEngine(handlers: [sync] + handlers, store: sync, environment: .bundle)
        let bundleIdentifier = Bundle.main.bundleIdentifier ?? app.rawValue
        await container.start(engine, subscriptionID: "tableside-sync-\(bundleIdentifier)") {
            await sync.use(engine)
            await sync.observeChanges()
        }
        Task { await sync.drawPictures() }
        return sync
    }

    /// Follows the library's changes, made here or by another app on the device.
    private func observeChanges() {
        observer = SharedLibraryChange.observe { [weak self] in
            Task { await self?.libraryChanged() }
        }
    }
}
