import SwiftUI

/// The lowest and highest level to show: a menu for each end, with a dash between (R8, tabletop-kit#150). Each menu
/// lists every level of the range and disables those its end can't take. The caller puts a title in front.
public struct LevelRangeMenus: View {
    private let levels: ClosedRange<Int>
    @Binding private var lowest: Int
    @Binding private var highest: Int
    private let title: (Int) -> String

    /// Ends that always hold a level. `title` names a level in the menus and their labels.
    public init(levels: ClosedRange<Int>, lowest: Binding<Int>, highest: Binding<Int>,
                title: @escaping (Int) -> String = { "\($0)" }) {
        self.levels = levels
        _lowest = lowest
        _highest = highest
        self.title = title
    }

    /// Ends where nil means no limit: such an end shows the range's end, and choosing the range's end clears it (R8.4).
    public init(levels: ClosedRange<Int>, lowest: Binding<Int?>, highest: Binding<Int?>,
                title: @escaping (Int) -> String = { "\($0)" }) {
        self.init(levels: levels, lowest: lowest.unlimited(at: levels.lowerBound),
                  highest: highest.unlimited(at: levels.upperBound), title: title)
    }

    public var body: some View {
        HStack {
            LevelMenu(name: "Lowest Level", value: $lowest, levels: levels,
                      allowed: LevelBounds.lowerChoices(in: levels, upper: highest), title: title)
            Text(verbatim: "–")
            LevelMenu(name: "Highest Level", value: $highest, levels: levels,
                      allowed: LevelBounds.upperChoices(in: levels, lower: lowest), title: title)
        }
    }
}

/// The levels each end of a range may take, so that the lower can't pass the upper: both may be the same level. The
/// other end may lie outside the range, as after switching to a game whose levels end sooner: it counts as the
/// range's nearest end (R8.2).
public enum LevelBounds {
    public static func lowerChoices(in range: ClosedRange<Int>, upper: Int) -> ClosedRange<Int> {
        range.lowerBound...range.clamped(upper)
    }

    public static func upperChoices(in range: ClosedRange<Int>, lower: Int) -> ClosedRange<Int> {
        range.clamped(lower)...range.upperBound
    }
}

// Disfavored: Field Guide and Turnkeeper have their own of these, and an app's own extension method doesn't hide the
// kit's, so without it their builds would fail as ambiguous until they delete their copies.
extension ClosedRange<Int> {
    /// The value, or the end of the range nearest to it.
    @_disfavoredOverload
    public func clamped(_ value: Int) -> Int {
        Swift.min(Swift.max(value, lowerBound), upperBound)
    }
}

/// A filter menu's label, drawn like the filters' pills: the system's menu button took the popover's colors only
/// after a choice, and was white until then.
public struct FilterMenuLabel: View {
    private let text: String

    public init(text: String) {
        self.text = text
    }

    public var body: some View {
        HStack(spacing: 4) {
            Text(text).lineLimit(1).truncationMode(.middle)
            Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).opacity(0.7)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(.quaternary, in: Capsule())
        .contentShape(Capsule())
    }
}

extension View {
    /// A menu that shows only its label, as the filters draw it.
    @_disfavoredOverload
    public func filterMenuStyle() -> some View {
        menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
    }
}

/// One end of the level range, as a menu of every level; those it can't take are grayed out.
private struct LevelMenu: View {
    let name: String
    @Binding var value: Int
    let levels: ClosedRange<Int>
    let allowed: ClosedRange<Int>
    let title: (Int) -> String

    var body: some View {
        Menu {
            ForEach(Array(levels), id: \.self) { level in
                Button { value = level } label: {
                    if level == value { Label(title(level), systemImage: "checkmark") } else { Text(title(level)) }
                }
                .disabled(!allowed.contains(level))
            }
        } label: {
            FilterMenuLabel(text: title(value)).monospacedDigit()
        }
        .filterMenuStyle()
        .fixedSize()
        .accessibilityLabel(name)
        .accessibilityValue(title(value))
    }
}

extension Binding<Int?> {
    /// The value, with nil read as the range's end, and the range's end written as nil.
    func unlimited(at end: Int) -> Binding<Int> {
        Binding<Int>(get: { wrappedValue ?? end }, set: { wrappedValue = $0 == end ? nil : $0 })
    }
}
