import Foundation

/// What reading the chosen photos or files gave: one document of those that could be read, and how many couldn't.
struct CaptureReading: Sendable {
    /// What was chosen, for the words to the user.
    enum Kind: Sendable {
        case photos, files
    }

    let kind: Kind
    /// Nil when none of them adds a page.
    let document: CapturedDocument?
    let chosen: Int
    let unread: Int

    /// What to ask the user about; nil when everything chosen is in the document.
    var incomplete: IncompleteCapture? {
        unread > 0 ? IncompleteCapture(reading: self) : nil
    }
}

/// A capture that lacks some of what the user chose: it asks before the app gets a document without them (R2.7).
struct IncompleteCapture: Sendable {
    private let reading: CaptureReading

    init(reading: CaptureReading) { self.reading = reading }

    /// The document of the rest; nil when nothing could be read.
    var document: CapturedDocument? { reading.document }

    /// "1 of 3 photos could not be read".
    var title: String {
        guard reading.chosen > 1 else { return "The \(noun(1)) could not be read" }
        return document == nil ? "None of the \(reading.chosen) \(noun(reading.chosen)) could be read"
            : "\(reading.unread) of \(reading.chosen) \(noun(reading.chosen)) could not be read"
    }

    /// Why that can be, and what to try.
    var advice: String {
        switch reading.kind {
        case .photos: "A photo kept in iCloud needs an internet connection. You can choose it again later."
        case .files: "Only PDFs and pictures can be added, and a damaged file can't be read."
        }
    }

    /// "Keep 2 Pages", for the document of the rest.
    var keepTitle: String {
        let pages = document?.pageCount ?? 0
        return pages == 1 ? "Keep 1 Page" : "Keep \(pages) Pages"
    }

    private func noun(_ count: Int) -> String {
        switch reading.kind {
        case .photos: count == 1 ? "photo" : "photos"
        case .files: count == 1 ? "file" : "files"
        }
    }
}
