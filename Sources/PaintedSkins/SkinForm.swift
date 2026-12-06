import SwiftUI

/// Where a row sits in a form's section, for painting its part of the section's face on iOS. `section` names the
/// section within its form, and `count` is every row the section has, the ones outside a `ForEach` too: a wrong count
/// paints the face wrongly, never the rows.
public struct SkinFormRowPlace: Hashable, Sendable {
    public var section: String
    public var index: Int
    public var count: Int

    public init(section: String, index: Int, count: Int) {
        self.section = section
        self.index = index
        self.count = count
    }
}

/// The heights of a section's rows, as they are laid out. A row not laid out yet, such as one scrolled out of a
/// list's reach, counts as the average of the others.
struct SkinSectionHeights: Equatable {
    private(set) var heights: [Int: CGFloat] = [:]

    mutating func record(_ height: CGFloat, at index: Int) {
        heights[index] = height
    }

    /// Where a row's part lies in the face. The row's own height is the one it has now, which may not be recorded yet.
    func span(of place: SkinFormRowPlace, height rowHeight: CGFloat) -> SkinFaceSpan {
        let known = heights.filter { $0.key < place.count && $0.key != place.index }.map(\.value) + [rowHeight]
        let average = known.reduce(0, +) / CGFloat(known.count)
        let height = { (index: Int) in index == place.index ? rowHeight : heights[index] ?? average }
        return SkinFaceSpan(offset: (0..<place.index).map(height).reduce(0, +),
                            total: (0..<max(place.count, place.index + 1)).map(height).reduce(0, +))
    }
}

/// Where a row's part lies in its section's face: its offset from the face's top, and the face's whole height.
struct SkinFaceSpan: Equatable {
    var offset: CGFloat
    var total: CGFloat
}

/// Every section's heights in one form, shared by its rows' backgrounds.
@MainActor @Observable
final class SkinFormLayout {
    private var sections: [String: SkinSectionHeights] = [:]

    func record(_ height: CGFloat, for place: SkinFormRowPlace) {
        guard sections[place.section]?.heights[place.index] != height else { return }
        sections[place.section, default: SkinSectionHeights()].record(height, at: place.index)
    }

    func span(of place: SkinFormRowPlace, height: CGFloat) -> SkinFaceSpan {
        (sections[place.section] ?? SkinSectionHeights()).span(of: place, height: height)
    }
}

extension EnvironmentValues {
    /// The form's layout, which `skinForm` sets. A row outside one paints its whole face.
    @Entry var skinFormLayout: SkinFormLayout?
}

extension View {
    /// Paints a grouped `Form`: each section has the edge's face, over the skin's background. In Flat the form is left
    /// as it is.
    ///
    /// On the Mac a form draws each section as a `GroupBox`, which this restyles, so the rows need nothing more. A
    /// `GroupBox` inside a section keeps the system's look. On iOS a form section has no view of its own: each row
    /// paints its part of the face with `skinFormRow(_:edge:)`.
    public func skinForm(_ edge: SkinEdge) -> some View {
        modifier(SkinForm(edge: edge))
    }

    /// Paints a row's part of its section's face on iOS, where the section has no view of its own (see `skinForm`).
    /// On the Mac and in Flat it does nothing.
    public func skinFormRow(_ place: SkinFormRowPlace, edge: SkinEdge) -> some View {
        modifier(SkinFormRow(place: place, edge: edge))
    }
}

private struct SkinForm: ViewModifier {
    let edge: SkinEdge
    @Environment(\.skin) private var skin
    @State private var layout = SkinFormLayout()

    func body(content: Content) -> some View {
        if skin.face(edge.slot) == nil {
            content
        } else {
            content
                // Headers and footers lie on the background: its ink. Each section's face gives its rows their own.
                .skinInk(on: .background)
                #if os(macOS)
                .groupBoxStyle(SkinSectionBoxStyle(edge: edge))
                #endif
                .scrollContentBackground(.hidden)
                .background { SkinBackground { Color.clear }.ignoresSafeArea() }
                .environment(\.skinFormLayout, layout)
        }
    }
}

#if os(macOS)
/// A Mac form's section in its edge's face, with the room the edge needs. A `GroupBox` inside the section keeps the
/// system's look; one with a label shows it above its content.
private struct SkinSectionBoxStyle: GroupBoxStyle {
    let edge: SkinEdge

    func makeBody(configuration: Configuration) -> some View {
        SkinSectionBox(edge: edge, configuration: configuration)
    }
}

private struct SkinSectionBox: View {
    /// The room a Mac form's rows already have inside a section (macOS 27), which the edge's inset includes. If the
    /// rows sit too far in or out of a painted section on a later macOS, this is the number to look at.
    static let rowPadding: CGFloat = 10

    let edge: SkinEdge
    let configuration: GroupBoxStyleConfiguration
    @Environment(\.skin) private var skin

    var body: some View {
        if let face = skin.face(edge.slot) {
            VStack(alignment: .leading) {
                configuration.label
                configuration.content
            }
            .groupBoxStyle(.automatic)
            .padding(.vertical, 4)
            .padding(.horizontal, max(0, face.edgeInset(forWidth: SkinFrame.narrowWidth) - Self.rowPadding))
            .modifier(SkinPaint(face: face, tint: .standard))
            .padding(.vertical, face.overhang)
        } else {
            GroupBox(configuration)
        }
    }
}
#endif

extension SkinFace {
    /// How far a frame stands out past the face, so that two sections' frames don't touch: its reach, and half a
    /// stud, which is centered where the rails cross. Other corners lie inside.
    var overhang: CGFloat {
        guard let frame else { return 0 }
        guard case .studs = frame.corners else { return frame.reach }
        return frame.cornerSize.height / 2 + frame.reach
    }
}

private struct SkinFormRow: ViewModifier {
    let place: SkinFormRowPlace
    let edge: SkinEdge
    @Environment(\.skin) private var skin
    @Environment(\.skinFormLayout) private var layout

    func body(content: Content) -> some View {
        #if os(iOS)
        if let face = skin.face(edge.slot) {
            content
                .modifier(SkinInked(face: face))
                .listRowBackground(SkinFaceSlice(face: face, place: place, layout: layout).environment(\.skin, skin))
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// The part of a section's face that one row shows. Every row draws the same face, as tall as the whole section, moved
/// up by the rows above it and cut to its own: so the stretch and the tiles run on across the rows. A row records its
/// height when it changes and when the row moves, since a row in a `ForEach` keeps its view when its index changes.
struct SkinFaceSlice: View {
    let face: SkinFace
    let place: SkinFormRowPlace
    let layout: SkinFormLayout?
    @State private var height: CGFloat?

    var body: some View {
        GeometryReader { geometry in
            let span = layout?.span(of: place, height: geometry.size.height)
                ?? SkinFaceSpan(offset: 0, total: geometry.size.height)
            Color.clear
                .modifier(SkinPaint(face: face, tint: .standard))
                .frame(width: geometry.size.width, height: span.total)
                .offset(y: -span.offset)
        }
        .clipped()
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured in
            height = measured
            layout?.record(measured, for: place)
        }
        .onChange(of: place) { _, moved in
            if let height { layout?.record(height, for: moved) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
