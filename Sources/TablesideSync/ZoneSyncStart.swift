import CloudKit
import Foundation

/// Starting to sync an app's own zones. Unit tests can't reach this: a container without the entitlement stops the
/// process. What can be decided without CloudKit is in `SyncEngine.start`.
extension ZoneSync {
    /// Starts syncing the handlers' zones through the user's private database. Nil when the build names no container
    /// or iCloud isn't available.
    ///
    /// - Parameters:
    ///   - containerIdentifier: The container, from an `Info.plist` key that only builds with its entitlement have:
    ///     CloudKit stops an app that opens a container it isn't entitled to, and an empty name is all this can check.
    ///     Start only one engine for each container, as `CKSyncEngine` wants a database of its own.
    ///   - store: Where the engine's state is kept. A handler that couldn't save what was fetched must be able to drop
    ///     the state and ignore later ones, so that the next start fetches it again: the state is past those records.
    ///   - subscriptionID: The database subscription to use; nil for the one the engine finds or makes.
    ///   - ready: Is given the engine before it starts, so that a handler can tell it of changes made meanwhile.
    public static func start(containerIdentifier: String, handlers: [any SyncZoneHandler], store: any SyncStateStore,
                             environment: SyncEnvironment = .bundle, subscriptionID: String? = nil,
                             ready: @Sendable (ZoneSync) async -> Void) async -> ZoneSync? {
        guard let container = await SyncContainer(identifier: containerIdentifier) else { return nil }
        let engine = SyncEngine(handlers: handlers, store: store, environment: environment)
        await container.start(engine, subscriptionID: subscriptionID) { await ready(ZoneSync(engine: engine)) }
        return ZoneSync(engine: engine)
    }
}

/// An iCloud container the user can sync with, and the one way an engine starts on it.
struct SyncContainer {
    let database: CKDatabase
    private let container: CKContainer

    /// Nil when the build names no container or iCloud isn't available. No `CKContainer` is made before the name is
    /// checked, as one the build has no entitlement for stops the app.
    init?(identifier: String) async {
        guard !identifier.isEmpty else { return nil }
        container = CKContainer(identifier: identifier)
        database = container.privateCloudDatabase
        guard (try? await container.accountStatus()) == .available else { return nil }
    }

    /// Starts `engine` on the database; `ready` runs before it syncs.
    func start(_ engine: SyncEngine, subscriptionID: String?, ready: @Sendable () async -> Void) async {
        let user = try? await container.userRecordID()
        await engine.start(as: user?.recordName, ready: ready) {
            await engine.attach(to: database, subscriptionID: subscriptionID)
        }
    }
}
