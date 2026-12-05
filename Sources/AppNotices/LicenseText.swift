import Foundation

/// A license the app's bundled content requires it to ship in full, such as the Open Game License.
public struct LicenseText: Codable, Hashable, Sendable {
    public let title: String
    public let text: String

    public init(title: String, text: String) {
        self.title = title
        self.text = text
    }

    /// The file `prepare(folder:)` writes into a license folder.
    public static let preparedFileName = "licenses.json"

    /// The folder's licenses, from its prepared file when it has one, so a launch parses no Markdown; otherwise
    /// read from its text files (`all(in:)`).
    public static func bundled(in folder: URL) -> [LicenseText] {
        prepared(in: folder) ?? all(in: folder)
    }

    /// At build time: writes the folder's licenses (`all(in:)`) as plain text into its prepared file. Run by an
    /// app's import step after it copies the license files.
    public static func prepare(folder: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(all(in: folder))
            .write(to: folder.appendingPathComponent(preparedFileName), options: .atomic)
    }

    /// The licenses in the folder's prepared file; nil when it has none or it can't be read.
    public static func prepared(in folder: URL) -> [LicenseText]? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(preparedFileName)) else { return nil }
        return try? JSONDecoder().decode([LicenseText].self, from: data)
    }

    /// Every `.md` and `.txt` file in the folder, sorted by name and titled by it ("Open Game License.md" is
    /// "Open Game License"), with Markdown turned into plain text; none when the folder is missing.
    public static func all(in folder: URL) -> [LicenseText] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { ["md", "txt"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .compactMap { file in
                guard let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
                let isMarkdown = file.pathExtension.lowercased() == "md"
                return LicenseText(title: file.deletingPathExtension().lastPathComponent,
                                   text: isMarkdown ? MarkdownPlainText.convert(text) : text)
            }
    }
}
