import Foundation

/// A fresh, empty folder for a test. It lives until the test process ends and is then removed with everything in it, so
/// hand its path to nothing that runs longer.
public func temporaryFolder() -> URL {
    let url = processFolder.appendingPathComponent(UUID().uuidString)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// The one folder all of this process's temporary folders are in. The first use makes it and asks for its removal at
/// exit; an app that links this library without calling `temporaryFolder()` gets neither. A process that crashes or is
/// killed leaves it behind.
private let processFolder: URL = {
    atexit { try? FileManager.default.removeItem(at: processFolder) }
    return FileManager.default.temporaryDirectory.appendingPathComponent("TabletopKitTests-\(UUID())")
}()
