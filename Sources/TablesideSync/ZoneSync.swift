/// Syncing an app's own zones, in its own iCloud container, without the shared library: what `start` gives an app to
/// tell the engine about changes (library sync design, "Without the library"). An app that syncs the library passes
/// its handlers to `LibrarySync.start` instead, unless their records live in another container.
///
/// Keep it for as long as the app syncs: `CKSyncEngine` holds its delegate weakly, so the engine stops with the last
/// copy of this.
public struct ZoneSync: Sendable {
    let engine: SyncEngine

    /// Queues what the handlers have to send now. Call it after a change made on this device.
    public func handlersChanged() async {
        await engine.handlersChanged()
    }

    /// Saves the handlers' zones and queues what they have to send, as at a first start. Call it when the user turns
    /// syncing back on after deleting the app's iCloud data, since the zones are gone then.
    public func uploadEverything() async {
        await engine.uploadEverything()
    }
}
