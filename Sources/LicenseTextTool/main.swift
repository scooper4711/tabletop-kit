import AppNotices
import Foundation

/// `LicenseTextTool FOLDER`
///   Writes FOLDER's licenses as plain text into `FOLDER/licenses.json` (`LicenseText.prepare(folder:)`), so the
///   app's About screen parses no Markdown at run time. Apps' import scripts run it after copying the licenses:
///   `swift run LicenseTextTool Generated/Licenses`.
let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 1 else {
    FileHandle.standardError.write(Data("Usage: LicenseTextTool FOLDER\n".utf8))
    exit(2)
}
let folder = URL(fileURLWithPath: arguments[0], isDirectory: true)
do {
    try LicenseText.prepare(folder: folder)
    let count = LicenseText.prepared(in: folder)?.count ?? 0
    print("Prepared \(count) licenses in \(folder.appendingPathComponent(LicenseText.preparedFileName).path).")
} catch {
    FileHandle.standardError.write(Data("Preparing the licenses in \(folder.path) failed: \(error)\n".utf8))
    exit(1)
}
