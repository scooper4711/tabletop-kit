import CloudKit
import Foundation

/// A deleted zone and why, as a fetch reports it.
typealias ZoneDeletion = (zoneID: CKRecordZone.ID, reason: CKDatabase.DatabaseChange.Deletion.Reason)

/// One `CKSyncEngine` for an app's private database, shared by the owners of its zones (library sync design, "The
/// engine"): it routes what is fetched and sent to the handler whose zone it is in, and queues what each handler
/// has to send. The CloudKit side is in `SyncEngineCloudKit`; everything here takes plain values, so tests reach it.
actor SyncEngine {
    private let handlers: [any SyncZoneHandler]
    private let store: any SyncStateStore
    private let environment: SyncEnvironment
    private var queue: (any SyncChangeQueue)?
    private var refusals = SaveRefusals()
    /// The reason for the refusals the handlers were last told.
    private var toldReason: String?
    /// The CloudKit engine, kept alive for as long as this one is.
    var engine: CKSyncEngine?

    init(handlers: [any SyncZoneHandler], store: any SyncStateStore, environment: SyncEnvironment = .production) {
        self.handlers = handlers
        self.store = store
        self.environment = environment
    }

    /// Sends changes to `queue` from now on. A start then queues what there is to send: `uploadEverything()` the
    /// first time, `handlersChanged()` every time after.
    func use(_ queue: any SyncChangeQueue) {
        self.queue = queue
    }

    /// Tells the handlers whose iCloud this is, when that is known, then runs `ready`, which hands this engine to those
    /// who tell it of changes, and only then `attach`, which lets it sync.
    func start(as user: String?, ready: @Sendable () async -> Void, attach: @Sendable () async -> Void) async {
        if let user { await accountKnown(user) }
        await ready()
        await attach()
    }

    /// Queues what every handler has to send now, as at every start but the first.
    func handlersChanged() async {
        for handler in handlers { await queueChanges(of: handler) }
    }

    /// Queues every handler's zones and what it has to send, as at a first start.
    func uploadEverything() async {
        for handler in handlers { await upload(handler) }
    }

    /// The record to save, from the handler whose zone it is in. With none to save, the save is forgotten: the
    /// engine would otherwise keep it pending forever.
    func record(for recordID: CKRecord.ID) async -> CKRecord? {
        guard let handler = await handler(owning: recordID.zoneID),
              let record = await handler.record(for: recordID) else {
            queue?.remove([.save(recordID)])
            return nil
        }
        return record
    }

    /// The zones no fetch may bring.
    func unfetchedZones() async -> [CKRecordZone.ID] {
        var zones: [CKRecordZone.ID] = []
        for handler in handlers { zones += await handler.unfetchedZones() }
        return zones
    }

    /// Hands fetched changes to the handlers whose zones they are in. Merging them can leave something to send.
    func receive(_ changes: FetchedChanges) async {
        for handler in handlers {
            let own = changes.within(Set(await handler.zones()))
            guard !own.isEmpty else { continue }
            await handler.received(own)
            await queueChanges(of: handler)
        }
    }

    /// Tells the handlers what the server took and what it refused, and queues again what settling left to send. A
    /// record refused for good isn't queued with it, as it would come straight back: it goes up with the next change,
    /// fetch or start.
    func sent(_ changes: SentChanges) async {
        for handler in handlers {
            let own = changes.within(Set(await handler.zones()))
            guard !own.isEmpty else { continue }
            await handler.sent(saved: own.saved, deleted: own.gone)
            refusals.update(with: own)
            guard own.hasFailures else { continue }
            if await handler.settle(own.failedSaves) {
                await upload(handler)
            } else {
                await queueChanges(of: handler, except: own.refusedSaves)
            }
        }
        await tellRefusals()
    }

    /// Tells the handlers whose iCloud this is now, and after a sign-in sends what they then have to send.
    func accountChanged(_ change: CKSyncEngine.Event.AccountChange.ChangeType) async {
        refusals.forgetAll()
        await tellRefusals()
        switch change {
        case .signIn(let user): await signedIn(as: user)
        case .switchAccounts(_, let user): await signedIn(as: user)
        case .signOut: for handler in handlers { await handler.accountChanged(to: nil) }
        @unknown default: break
        }
    }

    /// Tells the handlers whose iCloud this is, in this environment, before the engine loads any state.
    func accountKnown(_ user: String) async {
        let account = environment.accountName(of: user)
        for handler in handlers { await handler.accountChanged(to: account) }
    }

    /// Tells every handler of the deleted zones, and uploads again for those that ask.
    func zonesDeleted(_ deletions: [ZoneDeletion]) async {
        refusals.forget(in: deletions.map(\.zoneID))
        await tellRefusals()
        for handler in handlers {
            var uploadsAgain = false
            for deletion in deletions {
                let asks = await handler.zoneDeleted(deletion.zoneID, reason: deletion.reason)
                uploadsAgain = uploadsAgain || asks
            }
            if uploadsAgain { await upload(handler) }
        }
    }

    /// Fetches from the start the zones handlers ask for (`zonesToRefetch`), one at a time, beside the engine's
    /// own fetches. A zone the engine never fetches, or one the handler doesn't own, is left out.
    func refetchZones(using fetcher: any ZoneFetcher) async {
        let unfetched = Set(await unfetchedZones())
        for handler in handlers {
            let owned = Set(await handler.zones()).subtracting(unfetched)
            for zoneID in await handler.zonesToRefetch() where owned.contains(zoneID) {
                await refetch(zoneID, of: handler, using: fetcher)
            }
        }
    }

    func phaseChanged(_ phase: SyncPhase) async {
        for handler in handlers { await handler.phaseChanged(phase) }
    }

    func savedState() async -> Data? {
        await store.load()
    }

    func saveState(_ state: Data) async {
        await store.save(state)
    }

    // MARK: Helpers

    private func signedIn(as user: CKRecord.ID) async {
        await accountKnown(user.recordName)
        await uploadEverything()
    }

    /// Hands each page to the handler and queues what merging it left. A missing zone holds nothing to fetch; any
    /// other failure leaves the zone for the next start.
    private func refetch(_ zoneID: CKRecordZone.ID, of handler: any SyncZoneHandler,
                         using fetcher: any ZoneFetcher) async {
        do {
            try await fetcher.fetchAll(in: zoneID) { page in
                await self.deliverRefetched(page.within([zoneID]), to: handler)
            }
        } catch let error as CKError where error.code == .zoneNotFound {
            // Nothing was ever saved there: finished.
        } catch {
            return
        }
        await handler.refetchFinished(zoneID)
    }

    private func deliverRefetched(_ page: FetchedChanges, to handler: any SyncZoneHandler) async {
        guard !page.isEmpty else { return }
        await handler.refetched(page)
        await queueChanges(of: handler)
    }

    private func upload(_ handler: any SyncZoneHandler) async {
        queue?.saveZones(await handler.zones())
        await queueChanges(of: handler)
    }

    private func queueChanges(of handler: any SyncZoneHandler, except held: Set<SyncChange> = []) async {
        let pending = await handler.pendingChanges()
        refusals.keep(waiting: pending, in: await handler.zones())
        await tellRefusals()
        let changes = pending.filter { !held.contains($0) }
        if !changes.isEmpty { queue?.add(changes) }
    }

    /// Tells every handler when what iCloud refuses has changed: the library's shows it for all of them.
    private func tellRefusals() async {
        let reason = refusals.reason
        guard reason != toldReason else { return }
        toldReason = reason
        for handler in handlers { await handler.savesRefused(reason) }
    }

    private func handler(owning zoneID: CKRecordZone.ID) async -> (any SyncZoneHandler)? {
        for handler in handlers where await handler.zones().contains(zoneID) { return handler }
        return nil
    }
}
