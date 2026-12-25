#if os(macOS)
import SwiftUI
import Testing
@testable import PaintedSkins

@MainActor
@Suite("The room inside an edge")
struct SkinEdgePaddingTests {
    let components = SkinComponentTests()

    /// A `LazyVStack` whose estimate was off does this. Centered in the height it first reported, it moved the
    /// section's title into the frame's upper edge (tabletop-kit#137).
    @Test("Content laid out shorter than the height it reported stays at the top", arguments: SkinEdge.allCases)
    func staleHeight(edge: SkinEdge) throws {
        try components.withSkins { (shared: Skin) throws in
            let skin = Skin(table: shared.table.withAllGroups, art: shared.art)
            let placements = Placements()
            let view = ShrinkingLayout(placements: placements) { Color.red }
                .skinEdgePadding(edge).environment(\.skin, skin)
                .frame(maxHeight: .infinity, alignment: .top)
            _ = try components.display(view, size: CGSize(width: 200, height: 300))
            let inside = placements.origins.filter { $0.x > 0 }
            #expect(!inside.isEmpty, "\(skin.id): never placed inside the edge")
            // The room is the same on every side, so content at the top is as far from the top as from the side.
            #expect(inside.allSatisfy { $0.y == $0.x }, "\(skin.id): \(inside)")
        }
    }
}

/// Where a layout was placed, and how often it was asked for its size.
private final class Placements {
    var origins: [CGPoint] = []
    var sizeRequests = 0
}

/// Reports 100 points when first asked for its size, and 40 from then on.
private struct ShrinkingLayout: Layout {
    let placements: Placements

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        placements.sizeRequests += 1
        return CGSize(width: proposal.width ?? 50, height: placements.sizeRequests == 1 ? 100 : 40)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        placements.origins.append(bounds.origin)
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
#endif
