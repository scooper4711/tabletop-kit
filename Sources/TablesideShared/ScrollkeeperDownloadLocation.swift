import Foundation

/// Where an app finds Scrollkeeper's downloads without asking. Apps look in this order: `sharedFolder(in:)`, then a
/// folder the user picked in the app and the app remembers (Pawn Shop's bookmark), then `previousFolder()`. An app
/// that remembers no pick uses `folder(in:)`. When all of them come back empty, the user picks the folder, starting
/// at `pickerStart(in:)`.
public enum ScrollkeeperDownloadLocation {
    /// Scrollkeeper's downloads, without a folder the app remembers: the shared folder, else the previous one.
    public static func folder(in scrollkeeperFolder: URL? = ToolkitGroup.scrollkeeperFolder()) -> URL? {
        sharedFolder(in: scrollkeeperFolder) ?? previousFolder()
    }

    /// The downloads in Scrollkeeper's folder in the App Group: where its library list says they are, when it can be
    /// listed; or, without a list the app can read, the group's `Files` when it holds anything. Nil when Scrollkeeper
    /// keeps them in a folder the user chose, or the app isn't in the group.
    public static func sharedFolder(in scrollkeeperFolder: URL? = ToolkitGroup.scrollkeeperFolder()) -> URL? {
        guard let folder = scrollkeeperFolder else { return nil }
        if case let .loaded(library) = ScrollkeeperLibrary.read(from: folder) {
            return library.downloadFolderURL(in: folder).flatMap { canList($0) ? $0 : nil }
        }
        let files = folder.appending(path: "Files", directoryHint: .isDirectory)
        let contents = (try? FileManager.default.contentsOfDirectory(atPath: files.path)) ?? []
        return contents.contains { !$0.hasPrefix(".") } ? files : nil
    }

    /// Where Scrollkeeper kept its downloads before it ran in the sandbox:
    /// `~/Library/Application Support/Scrollkeeper/Files` in the user's own home folder, not a sandbox's container,
    /// which `URL.applicationSupportDirectory` would give.
    public static var previousLocation: URL {
        realHomeDirectory.appending(path: "Library/Application Support/Scrollkeeper/Files", directoryHint: .isDirectory)
    }

    /// `location` when the app can list it, which only an app outside the sandbox can.
    public static func previousFolder(at location: URL = previousLocation) -> URL? {
        canList(location) ? location : nil
    }

    /// Where a folder picker starts: the folder the user chose in Scrollkeeper, when its library list names one,
    /// else `previousLocation`.
    public static func pickerStart(in scrollkeeperFolder: URL? = ToolkitGroup.scrollkeeperFolder()) -> URL {
        guard let folder = scrollkeeperFolder, case let .loaded(library) = ScrollkeeperLibrary.read(from: folder),
              !library.downloadFolder.isShared, let path = library.downloadFolder.path
        else { return previousLocation }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    private static func canList(_ folder: URL) -> Bool {
        (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) != nil
    }

    private static var realHomeDirectory: URL {
        guard let entry = getpwuid(getuid()), let directory = entry.pointee.pw_dir else {
            return URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        }
        return URL(fileURLWithPath: String(cString: directory), isDirectory: true)
    }
}
