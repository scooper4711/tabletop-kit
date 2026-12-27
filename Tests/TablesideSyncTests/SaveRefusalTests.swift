import CloudKit
import Foundation
import SharedLibraries
import Testing
@testable import TablesideSync

/// Saves iCloud refuses for good: which they are, that an app says so, and that they aren't sent over and over
/// (tabletop-kit#318).
@Suite struct SaveRefusalTests {
    let library = FakeHandler(zone: "Library")
    let campaigns = FakeHandler(zone: "Campaigns")
    let queue = RecordingQueue()
    let engine: SyncEngine

    init() async {
        engine = SyncEngine(handlers: [library, campaigns], store: MemoryStateStore())
        await engine.use(queue)
    }

    private func record(_ name: String, in zone: String = "Campaigns") -> CKRecord {
        CKRecord(recordType: "Thing", recordID: CKRecord.ID(recordName: name, zoneID: .init(zoneName: zone)))
    }

    /// Fails the saves of `records` with `code`, while they wait to be saved.
    private func fail(_ records: [CKRecord], with code: CKError.Code) async {
        await engine.sent(SentChanges(failedSaves: records.map { ($0, CKError(code)) }))
    }

    @Test func sortsEachErrorByWhatBecomesOfTheSave() {
        let retried: [CKError.Code] = [.notAuthenticated, .accountTemporarilyUnavailable, .networkFailure,
                                       .networkUnavailable, .requestRateLimited, .serviceUnavailable, .zoneBusy,
                                       .operationCancelled]
        let settled: [CKError.Code] = [.serverRecordChanged, .unknownItem, .zoneNotFound, .userDeletedZone,
                                       .quotaExceeded]
        let refused: [CKError.Code] = [.invalidArguments, .serverRejectedRequest, .permissionFailure,
                                       .limitExceeded, .internalError]
        #expect(retried.allSatisfy { FailedSaveOutcome($0) == .retriedByEngine })
        #expect(settled.allSatisfy { FailedSaveOutcome($0) == .settledByHandler })
        #expect(refused.allSatisfy { FailedSaveOutcome($0) == .refused })
        #expect(FailedSaveOutcome(.batchRequestFailed) == .failedWithBatch)
    }

    @Test func tellsEveryHandlerOfARefusalOnceUntilTheRecordIsSaved() async {
        let session = record("session"), party = record("party")
        await campaigns.setPending([.save(session.recordID)])
        await fail([session], with: .invalidArguments)
        await fail([session], with: .invalidArguments)
        #expect(await library.refusals.count == 1)
        #expect(await campaigns.refusals.count == 1)
        #expect(await library.refusals.last == CKError(.invalidArguments).localizedDescription)

        await engine.sent(SentChanges(saved: [party]))
        #expect(await library.refusals.count == 1, "another record's save says nothing of this one")
        await engine.sent(SentChanges(saved: [session]))
        #expect(await library.refusals.count == 2)
        #expect(await library.refusals.last == .some(nil))
    }

    @Test func sendsTheRestOfABatchAgainWithoutTheRefusedRecord() async {
        let refused = record("refused"), innocent = record("innocent")
        await campaigns.setPending([.save(refused.recordID), .save(innocent.recordID)])
        await engine.sent(SentChanges(failedSaves: [(refused, CKError(.serverRejectedRequest)),
                                                    (innocent, CKError(.batchRequestFailed))]))
        #expect(queue.added == [.save(innocent.recordID)])

        await campaigns.setPending([.save(refused.recordID)])
        await engine.sent(SentChanges(saved: [innocent]))
        #expect(await campaigns.saved == [innocent.recordID])
        #expect(queue.added == [.save(innocent.recordID)])

        await engine.handlersChanged()
        #expect(queue.added.last == .save(refused.recordID), "the next change sends it again")
    }

    @Test(arguments: [CKError.Code.serverRecordChanged, .networkFailure])
    func keepsARefusalWhenTheRecordNextFailsAnotherWay(_ code: CKError.Code) async {
        let session = record("session")
        await campaigns.setPending([.save(session.recordID)])
        await fail([session], with: .invalidArguments)
        await fail([session], with: code)
        #expect(await library.refusals.count == 1)
    }

    @Test func forgetsARefusalOfARecordThatNoLongerWaits() async {
        let session = record("session")
        await campaigns.setPending([.save(session.recordID)])
        await fail([session], with: .invalidArguments)
        await campaigns.setPending([])
        await engine.receive(FetchedChanges(modifications: [record("map", in: "Library")]))
        #expect(await library.refusals.count == 1, "only the owner of its zone can say that it doesn't wait")
        await engine.handlersChanged()
        #expect(await library.refusals.last == .some(nil))
    }

    @Test func forgetsRefusalsWithTheirZoneOrTheAccount() async {
        let session = record("session")
        await campaigns.setPending([.save(session.recordID)])
        await fail([session], with: .invalidArguments)
        await engine.zonesDeleted([(.init(zoneName: "Library"), .deleted)])
        #expect(await library.refusals.count == 1)
        await engine.zonesDeleted([(session.recordID.zoneID, .deleted)])
        #expect(await library.refusals.last == .some(nil))

        await fail([session], with: .invalidArguments)
        await engine.accountChanged(.signOut(previousUser: CKRecord.ID(recordName: "_user")))
        #expect(await library.refusals.count == 4)
        #expect(await library.refusals.last == .some(nil))
    }
}

/// What the library's status says of a refusal, and of what matters more.
@Suite struct RefusalStatusTests {
    /// The library's handler and an app's own, on one engine, as in Turnkeeper and Pawn Shop.
    let sync: LibrarySync
    let engine: SyncEngine
    let campaigns = FakeHandler(zone: "Campaigns")
    let session = CKRecord(recordType: "Session", recordID: CKRecord.ID(recordName: "session",
                                                                        zoneID: .init(zoneName: "Campaigns")))

    init() async throws {
        sync = try LibrarySync(folder: TestDevice().folder, app: .turnkeeper)
        await sync.prepare()
        engine = SyncEngine(handlers: [sync, campaigns], store: sync)
        await sync.use(engine)
        await engine.use(RecordingQueue())
        await campaigns.setPending([.save(session.recordID)])
        await engine.sent(SentChanges(failedSaves: [(session, CKError(.invalidArguments))]))
    }

    private var refusal: SyncStatus {
        .failed(SyncSettingsText.refusal(CKError(.invalidArguments).localizedDescription))
    }

    @Test func showsARefusalInTheAppsOwnZoneUntilItIsSaved() async {
        #expect(await sync.status == refusal)
        await engine.phaseChanged(.willSend)
        #expect(await sync.status == refusal, "a new try doesn't hide it")
        await engine.phaseChanged(.didSend)
        await engine.sent(SentChanges(saved: [session]))
        #expect(await sync.status == .upToDate)
    }

    @Test func showsAPauseBeforeARefusal() async {
        await engine.zonesDeleted([(LibraryRecordCoder.libraryZone, .purged)])
        #expect(await sync.status == .paused)
        await sync.resume()
        #expect(await sync.status == refusal)
    }

    @Test func showsAFullICloudBeforeARefusalAndNotAsOne() async throws {
        let note = CKRecord(recordType: "Note", recordID: .library("note-1"))
        await engine.sent(SentChanges(failedSaves: [(note, CKError(.quotaExceeded))]))
        #expect(await sync.status == .storageFull)
        await campaigns.setPending([])
        await engine.handlersChanged()
        await engine.sent(SentChanges(saved: [note]))
        #expect(await sync.status == .upToDate, "the full iCloud was no refusal, and the refused record doesn't wait")
    }
}
