/// A place a skin paints. An app adds its own by extending it, and gives them faces with `SkinTable.adding(_:)`.
public struct SkinSlot: RawRepresentable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let background = SkinSlot(rawValue: "background")
    public static let bar = SkinSlot(rawValue: "bar")
    public static let title = SkinSlot(rawValue: "title")
    public static let panel = SkinSlot(rawValue: "panel")
    /// The one thing a pane shows (`SkinEdge.subject`).
    public static let subject = SkinSlot(rawValue: "subject")
    /// A part of a screen that holds many things (`SkinEdge.section`).
    public static let section = SkinSlot(rawValue: "section")
    public static let groupHeader = SkinSlot(rawValue: "groupHeader")
    public static let listHeader = SkinSlot(rawValue: "listHeader")
    public static let level = SkinSlot(rawValue: "level")
    public static let standing = SkinSlot(rawValue: "standing")
    public static let standingAlternate = SkinSlot(rawValue: "standingAlternate")
    public static let field = SkinSlot(rawValue: "field")
    public static let row = SkinSlot(rawValue: "row")
    public static let rowSelected = SkinSlot(rawValue: "rowSelected")
    public static let rowActed = SkinSlot(rawValue: "rowActed")
    public static let numberBox = SkinSlot(rawValue: "numberBox")
    public static let portrait = SkinSlot(rawValue: "portrait")
    public static let chip = SkinSlot(rawValue: "chip")
    public static let gaugeTrack = SkinSlot(rawValue: "gaugeTrack")
    public static let gaugeFill = SkinSlot(rawValue: "gaugeFill")
    public static let gaugeFillAlarming = SkinSlot(rawValue: "gaugeFillAlarming")
    public static let gaugeEdge = SkinSlot(rawValue: "gaugeEdge")
    public static let button = SkinSlot(rawValue: "button")
    public static let buttonPrimary = SkinSlot(rawValue: "buttonPrimary")
    public static let buttonTinted = SkinSlot(rawValue: "buttonTinted")
}

/// How a row stands among the others.
public enum SkinRowState: CaseIterable, Sendable {
    case waiting
    case selected
    case acted

    var slot: SkinSlot {
        switch self {
        case .waiting: return .row
        case .selected: return .rowSelected
        case .acted: return .rowActed
        }
    }
}
