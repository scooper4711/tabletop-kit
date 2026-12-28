import CloudKit
import Foundation

/// The CloudKit side of the engine: starting `CKSyncEngine` and handing its events to the actor's entry points. Unit
/// tests can't reach this (a container without the entitlement stops the process, and engine events have no public
/// initializers); the end-to-end check in docs/specs/library-sync covers it.
extension SyncEngine {
    /// Starts syncing `database`. An app that shares it with others keeps a subscription of its own, by
    /// `subscriptionID`; with none, `CKSyncEngine` uses the one it finds, or makes one.
    func attach(to database: CKDatabase, subscriptionID: String?) async {
        let saved = await savedState().flatMap {
            try? PropertyListDecoder().decode(CKSyncEngine.State.Serialization.self, from: $0)
        }
        var configuration = CKSyncEngine.Configuration(database: database, stateSerialization: saved, delegate: self)
        configuration.subscriptionID = subscriptionID
        let engine = CKSyncEngine(configuration)
        self.engine = engine
        use(EngineQueue(engine: engine))
        if saved == nil {
            await uploadEverything()
        } else {
            await handlersChanged()
        }
        Task { await self.refetchZones(using: DatabaseZoneFetcher(database: database)) }
    }
}

extension SyncEngine: CKSyncEngineDelegate {
    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        switch event {
        case .stateUpdate(let update):
            guard let state = try? PropertyListEncoder().encode(update.stateSerialization) else { return }
            await saveState(state)
        case .accountChange(let change):
            await accountChanged(change.changeType)
        case .fetchedDatabaseChanges(let changes):
            await zonesDeleted(changes.deletions.map { (zoneID: $0.zoneID, reason: $0.reason) })
        case .fetchedRecordZoneChanges(let changes):
            let deletions = changes.deletions.map {
                FetchedChanges.Deletion(recordID: $0.recordID, recordType: $0.recordType)
            }
            await receive(FetchedChanges(modifications: changes.modifications.map(\.record), deletions: deletions))
        case .sentRecordZoneChanges(let sent):
            let refused = sent.failedRecordSaves.map { (record: $0.record, error: $0.error) }
            await self.sent(SentChanges(saved: sent.savedRecords, failedSaves: refused,
                                        deleted: sent.deletedRecordIDs, failedDeletes: sent.failedRecordDeletes))
        default:
            if let phase = SyncPhase(event) { await phaseChanged(phase) }
        }
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext,
                                   syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let changes = syncEngine.state.pendingRecordZoneChanges.filter { context.options.scope.contains($0) }
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: changes) { recordID in
            await self.record(for: recordID)
        }
    }

    func nextFetchChangesOptions(_ context: CKSyncEngine.FetchChangesContext,
                                 syncEngine: CKSyncEngine) async -> CKSyncEngine.FetchChangesOptions {
        CKSyncEngine.FetchChangesOptions(scope: .allExcluding(await unfetchedZones()))
    }
}

extension SyncPhase {
    /// The phase an engine event starts or ends; nil for any other event.
    init?(_ event: CKSyncEngine.Event) {
        switch event {
        case .willFetchChanges: self = .willFetch
        case .didFetchRecordZoneChanges(let fetch) where fetch.error != nil: self = .fetchFailed
        case .didFetchChanges: self = .didFetch
        case .willSendChanges: self = .willSend
        case .didSendChanges: self = .didSend
        default: return nil
        }
    }
}

/// Fetches a zone of the database from the start, outside `CKSyncEngine`, which can only fetch from its saved change
/// token or, without saved state, every zone at once.
struct DatabaseZoneFetcher: ZoneFetcher {
    let database: CKDatabase

    func fetchAll(in zoneID: CKRecordZone.ID, page: @Sendable (FetchedChanges) async -> Void) async throws {
        var token: CKServerChangeToken?
        var moreComing = true
        while moreComing {
            let fetched = try await database.recordZoneChanges(inZoneWith: zoneID, since: token)
            let split = FetchResults.split(Array(fetched.modificationResultsByID.values))
            let deletions = fetched.deletions.map {
                FetchedChanges.Deletion(recordID: $0.recordID, recordType: $0.recordType)
            }
            await page(FetchedChanges(modifications: split.values.map(\.record), deletions: deletions))
            if let failure = split.failure {
                throw ZoneRefetchError.recordFailed(zone: zoneID.zoneName, underlying: failure)
            }
            token = fetched.changeToken
            moreComing = fetched.moreComing
        }
    }
}

/// A refetch that didn't bring every record, so it isn't finished and the next start tries again.
enum ZoneRefetchError: Error, CustomStringConvertible {
    case recordFailed(zone: String, underlying: any Error)

    var description: String {
        switch self {
        case let .recordFailed(zone, underlying):
            "Refetching zone \(zone) failed: a record didn't download (\(underlying.localizedDescription))."
        }
    }
}

/// Splits a page's per-record results into the records that came and the first failure, so the good ones are
/// applied and the failure still keeps the refetch from counting as finished.
enum FetchResults {
    static func split<Value>(_ results: [Result<Value, any Error>]) -> (values: [Value], failure: (any Error)?) {
        var values: [Value] = []
        var failure: (any Error)?
        for result in results {
            switch result {
            case .success(let value): values.append(value)
            case .failure(let error): failure = failure ?? error
            }
        }
        return (values, failure)
    }
}

/// Queues changes in a sync engine's state.
struct EngineQueue: SyncChangeQueue {
    let engine: CKSyncEngine

    func saveZones(_ zoneIDs: [CKRecordZone.ID]) {
        engine.state.add(pendingDatabaseChanges: zoneIDs.map { .saveZone(CKRecordZone(zoneID: $0)) })
    }

    func add(_ changes: [SyncChange]) {
        engine.state.add(pendingRecordZoneChanges: changes.map(\.pending))
    }

    func remove(_ changes: [SyncChange]) {
        engine.state.remove(pendingRecordZoneChanges: changes.map(\.pending))
    }
}

extension SyncChange {
    fileprivate var pending: CKSyncEngine.PendingRecordZoneChange {
        switch self {
        case .save(let recordID): .saveRecord(recordID)
        case .delete(let recordID): .deleteRecord(recordID)
        }
    }
}
