import Foundation

/// The note a stat block prints after a number, such as a creature's AC with its shield raised.
public enum StatNote {
    /// The note with the space before it, in parentheses unless it brings its own: " (18 with shield)" and
    /// " (13 when broken); construct armor". Empty when there is no note.
    public static func following(_ details: String) -> String {
        let note = details.trimmingCharacters(in: .whitespaces)
        guard !note.isEmpty else { return "" }
        return note.hasPrefix("(") ? " \(note)" : " (\(note))"
    }
}
