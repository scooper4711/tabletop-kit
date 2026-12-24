#if os(macOS)
import AppKit
import Foundation
import Testing
@testable import TablesideShared

/// A page setup that differs from the system's default in paper and orientation.
@MainActor
private func makeLandscapeA3() -> NSPrintInfo {
    let setup = NSPrintInfo()
    setup.paperSize = CGSize(width: 841.89, height: 1190.55)
    setup.orientation = .landscape
    return setup
}

@MainActor @Suite struct PageSetupArchiveTests {
    @Test func aPageSetupComesBackFromItsData() throws {
        let chosen = makeLandscapeA3()
        let data = try #require(PageSetupArchive.data(from: chosen))

        let restored = try #require(PageSetupArchive.setup(from: data))
        #expect(restored.paperSize == chosen.paperSize)
        #expect(restored.orientation == .landscape)
        #expect(restored.imageablePageBounds == chosen.imageablePageBounds)
        #expect(restored.printer.name == chosen.printer.name)
    }

    @Test func dataThatIsNotAPageSetupGivesNone() {
        #expect(PageSetupArchive.setup(from: Data("not a page setup".utf8)) == nil)
    }
}

@MainActor @Suite struct PageSetupStoreTests {
    private let storage = InMemorySettingsStorage()

    @Test func nothingIsSavedUntilAPageSetupIsChosen() {
        #expect(PageSetupStore(storage: storage).savedSetup == nil)
    }

    @Test func theChosenPageSetupIsKeptAcrossLaunches() throws {
        PageSetupStore(storage: storage).save(makeLandscapeA3())

        let restored = try #require(PageSetupStore(storage: storage).savedSetup)
        #expect(restored.paperSize == makeLandscapeA3().paperSize)
        #expect(restored.orientation == .landscape)
    }

    @Test func theAppsOwnDefaultsAreReadUnderTheKey() throws {
        let key = "PageSetupStoreTests.\(UUID().uuidString)"
        let data = try #require(PageSetupArchive.data(from: makeLandscapeA3()))
        UserDefaults.standard.register(defaults: [key: data])
        #expect(PageSetupStore(key: key).savedSetup?.orientation == .landscape)
    }

    @Test func aLaterChoiceReplacesTheSavedOne() {
        let store = PageSetupStore(storage: storage)
        store.save(makeLandscapeA3())
        let portrait = makeLandscapeA3()
        portrait.orientation = .portrait
        store.save(portrait)

        #expect(store.savedSetup?.orientation == .portrait)
    }

    @Test func eachKeyKeepsItsOwnSetup() {
        PageSetupStore(storage: storage, key: "sheetPageSetup").save(makeLandscapeA3())

        #expect(PageSetupStore(storage: storage).savedSetup == nil)
        #expect(PageSetupStore(storage: storage, key: "sheetPageSetup").savedSetup != nil)
    }

    @Test func aSavedSetupThatCannotBeReadIsIgnored() {
        storage.set(Data("not a page setup".utf8), forKey: PageSetupStore.defaultKey)

        #expect(PageSetupStore(storage: storage).savedSetup == nil)
    }
}
#endif
