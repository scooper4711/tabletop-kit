#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import PaintedSkins

/// On a Mac a click anywhere on a chip in a plain button's label lands, not only one on its letters: painted as in
/// Flat, whose own background takes it. CI has nobody logged in and skips this: run it by hand, on an unlocked Mac,
/// before a release that changes how a face is painted. After Turnkeeper's `StripClickTests` (Tracy).
@MainActor
@Suite("Clicks on a chip", .serialized,
       .enabled(if: CGSessionCopyCurrentDictionary() != nil, "Clicks need a desktop session"))
struct ChipClickTests {
    @Test("The whole chip takes a click, and nothing beside it does", arguments: [.flat] + SkinTable.painted)
    func wholeChip(in table: SkinTable) async throws {
        var clicks = 0
        let chip = Button { clicks += 1 } label: {
            Text("Dog").frame(width: 120, height: 40).skinChip { $0.background(.gray) }
        }.buttonStyle(.plain)
        let window = ClickWindow(chip, in: table)
        defer { window.close() }
        try await window.clickUntil(CGPoint(x: 60, y: 20)) { clicks > 0 }

        clicks = 0
        try await window.click(CGPoint(x: 15, y: 20))
        #expect(clicks == 1, "Left of its letters")
        try await window.click(CGPoint(x: 105, y: 32))
        #expect(clicks == 2, "Right of its letters and below them")
        try await window.click(CGPoint(x: 160, y: 20))
        #expect(clicks == 2, "Beside the chip")
    }
}

/// A window with a view at its top left, which clicks can be sent to. Points are counted from that corner. It has no
/// title bar, which would shift them.
@MainActor
private final class ClickWindow {
    private static let size = CGSize(width: 200, height: 60)
    private let window: NSWindow

    init(_ view: some View, in table: SkinTable) {
        window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.borderless],
                          backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view.environment(\.skin, Skin(table: table, art: .none))
            .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading))
        window.orderFront(nil)
    }

    func close() { window.close() }

    /// Clicks until it has worked, up to five seconds: a new window on a busy Mac loses the first clicks.
    func clickUntil(_ point: CGPoint, isDone: () -> Bool) async throws {
        for _ in 0..<50 where !isDone() { try await click(point) }
        try #require(isDone(), "No click arrived")
    }

    func click(_ point: CGPoint) async throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(with: type, location: NSPoint(x: point.x, y: Self.size.height - point.y),
                                           modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: window.windowNumber, context: nil, eventNumber: 1,
                                           clickCount: 1, pressure: 1)
            window.sendEvent(try #require(event))
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}
#endif
