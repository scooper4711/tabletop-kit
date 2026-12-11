import Foundation

/// A paper document brought into the app: one PDF of one or more pages, whatever it was captured from. Only the
/// library makes one (its memberwise initializer is internal), so every document has a page.
public struct CapturedDocument: Sendable, Equatable {
    /// The PDF, ready to be kept as a file and synced.
    public let pdf: Data
    /// How many pages the PDF has: at least one.
    public let pageCount: Int
}
