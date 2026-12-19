import TablesideShared
import Testing

struct LatinLookalikesTests {
    @Test(arguments: [
        ("Total \u{0425}\u{0420}", "Total XP"),
        ("Starting \u{0425}P", "Starting XP"),
        ("\u{0410}cP", "AcP"),
        ("T\u{043E}t\u{0430}l G\u{0420}", "Total GP"),
        ("\u{03A7}\u{03A1} Gained", "XP Gained"),
        ("Ky\u{0433}a", "Kyra"),
        ("\u{0410}\u{0425}\u{0415}", "AXE"),
        ("B\u{0410}\u{0421}\u{041A}P\u{0410}\u{0421}\u{041A}", "BACKPACK")
    ])
    func lookalikesBecomeLatin(recognized: String, printed: String) {
        #expect(LatinLookalikes.latinized(recognized) == printed)
    }

    @Test(arguments: ["Total XP", "1,234.5 gp", "PFS2 #6-04", "Zoë – Jalmeray’s Ж"])
    func otherTextIsLeftAlone(text: String) {
        #expect(LatinLookalikes.latinized(text) == text)
    }
}
