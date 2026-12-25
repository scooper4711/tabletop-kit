import Bestiary
import Foundation

/// Finds the entries that texts embed, and remembers what it handed out and what it couldn't: the books, so that no
/// embedded text ships without its credit, and the embeds left out, for the import report. Copies of a converter share
/// one resolver, so they must not convert at the same time.
final class EmbedResolver {
    private let compendium: CompendiumIndex
    /// The entries whose text is being converted, the outermost first.
    private var open: [String] = []
    private var books: Set<String> = []
    /// Each embed left out, with the reason → how often.
    private(set) var leftOut: [String: Int] = [:]

    init(compendium: CompendiumIndex) {
        self.compendium = compendium
    }

    /// What `convert` makes of the entry the request links to. Nil when the entry can't be found or embeds itself,
    /// also by way of another: the embed is left out then, and reported.
    func text(of request: EmbedRequest, convert: (JSONValue) -> String) -> String? {
        guard let id = compendium.id(forLink: request.link), let document = compendium.document(id) else {
            leaveOut(request.link, because: "not found")
            return nil
        }
        guard !open.contains(id) else {
            leaveOut(request.link, because: "embeds itself")
            return nil
        }
        open.append(id)
        defer { open.removeLast() }
        books.insert(document[path: "system.publication.title"].string.trimmingCharacters(in: .whitespacesAndNewlines))
        return convert(document)
    }

    /// The books of the entries embedded since the last call; an empty title stands for an entry that names none.
    func takeBooks() -> Set<String> {
        defer { books = [] }
        return books
    }

    private func leaveOut(_ link: String, because reason: String) {
        leftOut["\(link) (\(reason))", default: 0] += 1
    }
}
