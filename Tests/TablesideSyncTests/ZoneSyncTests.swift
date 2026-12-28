import CloudKit
import Foundation
import Testing
@testable import TablesideSync

/// Syncing an app's own zones without the library (library sync design, "Without the library"). A start on a real
/// container stops a test's process, so only one without a container is tried here.
@Suite struct ZoneSyncTests {
    private let handler = FakeHandler(zone: "Lore")
    private let queue = RecordingQueue()
    private let recordID = CKRecord.ID(recordName: "a", zoneID: CKRecordZone.ID(zoneName: "Lore"))

    private func sync() async -> ZoneSync {
        let engine = SyncEngine(handlers: [handler], store: MemoryStateStore())
        await engine.use(queue)
        await handler.setPending([.save(recordID)])
        return ZoneSync(engine: engine)
    }

    @Test func queuesOnlyTheRecordsWhenTheHandlersChanged() async {
        await sync().handlersChanged()

        #expect(queue.zones.isEmpty)
        #expect(queue.added == [.save(recordID)])
    }

    @Test func savesTheZonesTooWhenEverythingGoesUpAgain() async {
        await sync().uploadEverything()

        #expect(queue.zones.map(\.zoneName) == ["Lore"])
        #expect(queue.added == [.save(recordID)])
    }

    @Test func tellsTheAccountAndHandsOverTheEngineBeforeItSyncs() async {
        let engine = SyncEngine(handlers: [handler], store: MemoryStateStore())
        await handler.setPending([.save(recordID)])

        await engine.start(as: "user") {
            #expect(await handler.accounts == ["user"])
            await engine.handlersChanged()
            #expect(queue.added.isEmpty)
        } attach: {
            await engine.use(queue)
            await engine.handlersChanged()
        }

        #expect(queue.added == [.save(recordID)])
    }

    @Test func startsWithoutAnAccountWhenICloudDoesNotNameOne() async {
        let engine = SyncEngine(handlers: [handler], store: MemoryStateStore())

        await confirmation { attached in await engine.start(as: nil) {} attach: { attached() } }

        #expect(await handler.accounts.isEmpty)
    }

    @Test func startsNothingInABuildThatNamesNoContainer() async {
        let started = await ZoneSync.start(containerIdentifier: "", handlers: [handler],
                                           store: MemoryStateStore()) { _ in Issue.record("Nothing starts") }

        #expect(started == nil)
    }
}
