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
    /// The ground of a popover or a sheet, whose edge is the system's.
    public static let popover = SkinSlot(rawValue: "popover")
    public static let row = SkinSlot(rawValue: "row")
    public static let rowSelected = SkinSlot(rawValue: "rowSelected")
    public static let rowActed = SkinSlot(rawValue: "rowActed")
    public static let bannerRow = SkinSlot(rawValue: "bannerRow")
    public static let bannerRowSelected = SkinSlot(rawValue: "bannerRowSelected")
    public static let bannerRowActed = SkinSlot(rawValue: "bannerRowActed")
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

/// What a list's rows are made of. An app picks one for each of its lists.
public enum SkinRowLook: CaseIterable, Sendable {
    /// The skin's name plates: carved stone in Parchment, hexagons in Starship.
    case plate
    /// Parchment's paper banners, which Starship draws as its plates.
    case banner

    func slot(_ state: SkinRowState) -> SkinSlot {
        guard self == .banner else { return state.slot }
        switch state {
        case .waiting: return .bannerRow
        case .selected: return .bannerRowSelected
        case .acted: return .bannerRowActed
        }
    }
}
