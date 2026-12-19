import Foundation
import TablesideShared
import Testing

struct ScrollkeeperDownloadLocationTests {
    private let missing = FileManager.default.temporaryDirectory.appending(path: "missing-" + UUID().uuidString)

    @Test func findsTheSharedFolderTheListNames() throws {
        let scrollkeeper = FakeScrollkeeperFolder()
        try scrollkeeper.write(makeLibrary(titles: []))
        try scrollkeeper.addFile("Map.pdf")
        #expect(ScrollkeeperDownloadLocation.sharedFolder(in: scrollkeeper.url)?.standardizedFileURL
                == scrollkeeper.files.standardizedFileURL)
    }

    @Test func aFolderTheUserChoseInScrollkeeperIsNotShared() throws {
        let scrollkeeper = FakeScrollkeeperFolder()
        try scrollkeeper.write(makeLibrary(isShared: false, titles: []))
        try scrollkeeper.addFile("Map.pdf")
        #expect(ScrollkeeperDownloadLocation.sharedFolder(in: scrollkeeper.url) == nil)
    }

    @Test func withoutAListFilesCountsOnlyWhenItHoldsSomething() throws {
        let scrollkeeper = FakeScrollkeeperFolder()
        try FileManager.default.createDirectory(at: scrollkeeper.files, withIntermediateDirectories: true)
        try Data().write(to: scrollkeeper.files.appending(path: ".DS_Store"))
        #expect(ScrollkeeperDownloadLocation.sharedFolder(in: scrollkeeper.url) == nil)
        try scrollkeeper.addFile("Map.pdf")
        #expect(ScrollkeeperDownloadLocation.sharedFolder(in: scrollkeeper.url) != nil)
    }

    @Test func outsideTheGroupThereIsNoSharedFolder() {
        #expect(ScrollkeeperDownloadLocation.sharedFolder(in: nil) == nil)
    }

    @Test func thePreviousFolderIsInTheUsersOwnHomeFolder() {
        let location = ScrollkeeperDownloadLocation.previousLocation.path
        #expect(location.hasSuffix("/Library/Application Support/Scrollkeeper/Files"))
        #expect(!location.contains("/Containers/"))
    }

    @Test func thePreviousFolderCountsOnlyWhenItCanBeListed() throws {
        let scrollkeeper = FakeScrollkeeperFolder()
        #expect(ScrollkeeperDownloadLocation.previousFolder(at: missing) == nil)
        #expect(ScrollkeeperDownloadLocation.previousFolder(at: scrollkeeper.url) == scrollkeeper.url)
    }

    @Test func thePickerStartsInTheFolderChosenInScrollkeeper() throws {
        let scrollkeeper = FakeScrollkeeperFolder()
        let chosen = ScrollkeeperLibrary.DownloadFolder(isShared: false, path: "/Volumes/Games/Downloads")
        try scrollkeeper.write(ScrollkeeperLibrary(generatedAt: .now, downloadFolder: chosen, titles: []))
        #expect(ScrollkeeperDownloadLocation.pickerStart(in: scrollkeeper.url).path == "/Volumes/Games/Downloads")
        #expect(ScrollkeeperDownloadLocation.pickerStart(in: nil) == ScrollkeeperDownloadLocation.previousLocation)
    }
}
