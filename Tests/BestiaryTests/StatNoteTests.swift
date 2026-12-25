import Bestiary
import Testing

@Suite("Notes after a stat")
struct StatNoteTests {
    @Test("A note stands in one pair of parentheses", arguments: [
        ("18 with shield", " (18 with shield)"),
        ("(22 with shed scales)", " (22 with shed scales)"),
        (" (38 with shield raised)", " (38 with shield raised)"),
        ("(13 when broken); construct armor", " (13 when broken); construct armor"),
        ("Thresholds 130 (3 segments)", " (Thresholds 130 (3 segments))"),
        ("", ""), (" ", "")
    ])
    func onePairOfParentheses(details: String, expected: String) {
        #expect(StatNote.following(details) == expected)
    }
}
