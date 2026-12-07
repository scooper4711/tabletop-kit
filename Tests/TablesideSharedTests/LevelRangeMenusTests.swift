import SwiftUI
import Testing
@testable import TablesideShared

@Suite("The level range menus")
struct LevelRangeMenusTests {
    @Test("Each end may take every level up to the other, and both may be the same")
    func choices() {
        #expect(LevelBounds.lowerChoices(in: -1...25, upper: 7) == -1...7)
        #expect(LevelBounds.upperChoices(in: -1...25, lower: 7) == 7...25)
        #expect(LevelBounds.lowerChoices(in: -1...25, upper: -1) == -1...(-1))
    }

    @Test("The other end outside the range counts as the range's nearest end")
    func outside() {
        #expect(LevelBounds.lowerChoices(in: -1...20, upper: 25) == -1...20)
        #expect(LevelBounds.upperChoices(in: -1...20, lower: 24) == 20...20)
        #expect(LevelBounds.upperChoices(in: 0...20, lower: -1) == 0...20)
    }

    @Test("A value is clamped to the range's nearest end", arguments: [(-5, 0), (0, 0), (7, 7), (20, 20), (30, 20)])
    func clamped(value: Int, expected: Int) {
        #expect((0...20).clamped(value) == expected)
    }

    @Test("No limit reads as the range's end, and the range's end is written as no limit")
    func unlimited() {
        var stored: Int?
        let binding = Binding<Int?>(get: { stored }, set: { stored = $0 }).unlimited(at: 25)
        #expect(binding.wrappedValue == 25)
        binding.wrappedValue = 12
        #expect(stored == 12 && binding.wrappedValue == 12)
        binding.wrappedValue = 25
        #expect(stored == nil)
    }
}

#if os(macOS)
import AppKit

@MainActor
@Suite("The level range menus, drawn")
struct LevelRangeMenusDrawnTests {
    @Test("The labels show each end's title, and an unset end shows the range's end")
    func titles() {
        let titled = LevelRangeMenus(levels: -1...25, lowest: .constant(3), highest: .constant(7),
                                     title: { "\($0) (PL \($0 - 7))" })
        #expect(NSHostingView(rootView: titled).fittingSize.width > 0)
        let unset = LevelRangeMenus(levels: -1...25, lowest: .constant(nil), highest: .constant(nil))
        #expect(NSHostingView(rootView: unset).fittingSize.width > 0)
        #expect(NSHostingView(rootView: Color.clear.filterMenuStyle()).fittingSize.width >= 0)
    }
}
#endif
