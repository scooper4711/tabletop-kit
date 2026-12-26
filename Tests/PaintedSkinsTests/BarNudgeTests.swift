@testable import PaintedSkins
import Testing

/// What a test can show of the bar that is set again on iOS 18; the bar itself takes a picture.
struct BarNudgeTests {
    @Test("The ground changes whether one page has gone or several at once", arguments: 1...15)
    func groundChanges(pages: Int) {
        for before in 0..<32 {
            #expect(BarNudge.opacity(pagesGone: before) != BarNudge.opacity(pagesGone: before + pages))
        }
    }

    @Test("The change is too small to see: less than half a step of a color")
    func changeIsInvisible() {
        for count in 0..<64 {
            let opacity = BarNudge.opacity(pagesGone: count)
            #expect(opacity <= 1)
            #expect((1 - opacity) * 255 < 0.5)
        }
    }
}
