import ArtPieces
import CoreGraphics

// The faces' coding (R5a.25, `skin-data-format.md`): written by hand, so every field is written and "none" is null.

extension SkinInk: Codable {
    private enum CodingKeys: String, CodingKey {
        case accent, primary, secondary
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(color: accent, forKey: .accent)
        try container.encode(color: primary, forKey: .primary)
        try container.encode(color: secondary, forKey: .secondary)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(primary: try container.decodeColor(forKey: .primary),
                  secondary: try container.decodeColor(forKey: .secondary),
                  accent: try container.decodeColor(forKey: .accent))
    }
}

extension SkinFace: Codable {
    private enum CodingKeys: String, CodingKey {
        case contentOffset, frame, front, ground, ink, isTextShadowed, layers, otherInks, runsUnderSafeArea, shape
        case wordsArea
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(contentOffset, forKey: .contentOffset)
        try container.encode(frame, forKey: .frame)
        try container.encode(front, forKey: .front)
        try container.encode(color: ground, forKey: .ground)
        try container.encode(ink, forKey: .ink)
        try container.encode(isTextShadowed, forKey: .isTextShadowed)
        try container.encode(layers, forKey: .layers)
        try container.encode(otherInks, forKey: .otherInks)
        try container.encode(runsUnderSafeArea, forKey: .runsUnderSafeArea)
        try container.encode(shape, forKey: .shape)
        try container.encode(wordsArea.map(SkinDataRect.init), forKey: .wordsArea)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(try container.decode([SkinLayer].self, forKey: .layers),
                  ground: try container.decodeColor(forKey: .ground),
                  ink: try container.decode(SkinInk.self, forKey: .ink))
        contentOffset = try container.decode(CGFloat.self, forKey: .contentOffset)
        frame = try container.decode(SkinFrame?.self, forKey: .frame)
        front = try container.decode([SkinLayer].self, forKey: .front)
        isTextShadowed = try container.decode(Bool.self, forKey: .isTextShadowed)
        otherInks = try container.decode([SkinInk].self, forKey: .otherInks)
        runsUnderSafeArea = try container.decode(Bool.self, forKey: .runsUnderSafeArea)
        shape = try container.decode(SkinShape.self, forKey: .shape)
        wordsArea = try container.decode(SkinDataRect?.self, forKey: .wordsArea)?.rect
    }
}

extension SkinLayer: Codable {
    private enum CodingKeys: String, CodingKey {
        case caps, cut, middle, paint, reach, shade, tallest
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(caps, forKey: .caps)
        try container.encode(cut, forKey: .cut)
        try container.encode(middle, forKey: .middle)
        try container.encode(paint, forKey: .paint)
        try container.encode(reach, forKey: .reach)
        try container.encode(shade, forKey: .shade)
        // No limit is null: JSON has no infinity.
        try container.encode(tallest.isFinite ? tallest : nil, forKey: .tallest)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(try container.decode(Paint.self, forKey: .paint),
                  caps: try container.decode(Caps.self, forKey: .caps),
                  tallest: try container.decode(CGFloat?.self, forKey: .tallest) ?? .infinity,
                  middle: try container.decode(Middle.self, forKey: .middle))
        cut = try container.decode(SkinShape.self, forKey: .cut)
        reach = try container.decode(Reach.self, forKey: .reach)
        shade = try container.decode(Double.self, forKey: .shade)
    }
}

extension SkinLayer.Paint: Codable {
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: SkinDataKey.self)
        switch self {
        case .piece(let name):
            try container.encode(kind: "piece", ["piece": name])
        case .shaded(let name, let color):
            try container.encode(kind: "shaded", ["piece": name], colors: ["color": color])
        case .tinted(let name, let standard):
            try container.encode(kind: "tinted", ["piece": name], colors: ["standard": standard])
        case .color(let color, let opacity):
            try container.encode(kind: "color", colors: ["color": color], numbers: ["opacity": opacity])
        case .line(let color, let thickness):
            try container.encode(kind: "line", colors: ["color": color], numbers: ["thickness": thickness])
        case .tintedOutline(let standard, let thickness):
            try container.encode(kind: "tintedOutline", colors: ["standard": standard],
                                 numbers: ["thickness": thickness])
        case .outline(let color, let thickness):
            try container.encode(kind: "outline", colors: ["color": color], numbers: ["thickness": thickness])
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: SkinDataKey.self)
        switch try container.decode(String.self, forKey: SkinDataKey("kind")) {
        case "piece": self = .piece(try container.string("piece"))
        case "shaded": self = .shaded(try container.string("piece"), try container.color("color"))
        case "tinted": self = .tinted(try container.string("piece"), standard: try container.color("standard"))
        case "color": self = .color(try container.color("color"), opacity: try container.number("opacity"))
        case "line": self = .line(try container.color("color"), thickness: try container.number("thickness"))
        case "tintedOutline":
            self = .tintedOutline(standard: try container.color("standard"),
                                  thickness: try container.number("thickness"))
        case "outline": self = .outline(try container.color("color"), thickness: try container.number("thickness"))
        case let kind: throw SkinDataError.unknownKind(kind, of: "paint")
        }
    }
}

extension SkinFrame: Codable {
    private enum CodingKeys: String, CodingKey {
        case corners, cornerSize, edge, inset, narrowEdge, narrowInset, reach
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(corners, forKey: .corners)
        try container.encode(SkinDataSize(cornerSize), forKey: .cornerSize)
        try container.encode(edge, forKey: .edge)
        try container.encode(inset, forKey: .inset)
        try container.encode(narrowEdge, forKey: .narrowEdge)
        try container.encode(narrowInset, forKey: .narrowInset)
        try container.encode(reach, forKey: .reach)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(edge: try container.decode(Edge.self, forKey: .edge),
                  narrowEdge: try container.decode(Edge.self, forKey: .narrowEdge))
        corners = try container.decode(Corners.self, forKey: .corners)
        cornerSize = try container.decode(SkinDataSize.self, forKey: .cornerSize).size
        inset = try container.decode(CGFloat.self, forKey: .inset)
        narrowInset = try container.decode(CGFloat.self, forKey: .narrowInset)
        reach = try container.decode(CGFloat.self, forKey: .reach)
    }
}

extension SkinFrame.Edge: Codable {
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: SkinDataKey.self)
        switch self {
        case .none:
            try container.encode(kind: "none")
        case .ring(let layer):
            try container.encode(kind: "ring")
            try container.encode(layer, forKey: SkinDataKey("layer"))
        case .rails(let name, let isUpright, let thickness):
            try container.encode(kind: "rails", ["piece": name], numbers: ["thickness": thickness])
            try container.encode(isUpright, forKey: SkinDataKey("isUpright"))
        case .outline(let color, let thickness):
            try container.encode(kind: "outline", colors: ["color": color], numbers: ["thickness": thickness])
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: SkinDataKey.self)
        switch try container.decode(String.self, forKey: SkinDataKey("kind")) {
        case "none": self = .none
        case "ring": self = .ring(try container.decode(SkinLayer.self, forKey: SkinDataKey("layer")))
        case "rails":
            self = .rails(try container.string("piece"),
                          isUpright: try container.decode(Bool.self, forKey: SkinDataKey("isUpright")),
                          thickness: try container.number("thickness"))
        case "outline": self = .outline(try container.color("color"), thickness: try container.number("thickness"))
        case let kind: throw SkinDataError.unknownKind(kind, of: "edge")
        }
    }
}

extension SkinFrame.Corners: Codable {
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: SkinDataKey.self)
        switch self {
        case .none: try container.encode(kind: "none")
        case .studs(let name): try container.encode(kind: "studs", ["piece": name])
        case .studsInside(let name): try container.encode(kind: "studsInside", ["piece": name])
        case .mirrored(let name): try container.encode(kind: "mirrored", ["piece": name])
        case .each(let names):
            try container.encode(kind: "each")
            try container.encode(names, forKey: SkinDataKey("pieces"))
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: SkinDataKey.self)
        switch try container.decode(String.self, forKey: SkinDataKey("kind")) {
        case "none": self = .none
        case "studs": self = .studs(try container.string("piece"))
        case "studsInside": self = .studsInside(try container.string("piece"))
        case "mirrored": self = .mirrored(try container.string("piece"))
        case "each": self = .each(try container.decode([String].self, forKey: SkinDataKey("pieces")))
        case let kind: throw SkinDataError.unknownKind(kind, of: "corners")
        }
    }
}

/// A size as `height` and `width`, rather than Core Graphics' array.
struct SkinDataSize: Codable {
    let height: CGFloat
    let width: CGFloat

    init(_ size: CGSize) {
        height = size.height
        width = size.width
    }

    var size: CGSize { CGSize(width: width, height: height) }
}

/// A rectangle as `height`, `width`, `x` and `y`.
struct SkinDataRect: Codable {
    let height: CGFloat
    let width: CGFloat
    let x: CGFloat // swiftlint:disable:this identifier_name
    let y: CGFloat // swiftlint:disable:this identifier_name

    init(_ rect: CGRect) {
        height = rect.height
        width = rect.width
        x = rect.minX
        y = rect.minY
    }

    var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}

extension KeyedEncodingContainer where Key == SkinDataKey {
    /// A `kind` and the values that go with it.
    mutating func encode(kind: String, _ strings: [String: String] = [:], colors: [String: HexColor] = [:],
                         numbers: [String: Double] = [:]) throws {
        try encode(kind, forKey: SkinDataKey("kind"))
        for (name, value) in strings { try encode(value, forKey: SkinDataKey(name)) }
        for (name, value) in colors { try encode(color: value, forKey: SkinDataKey(name)) }
        for (name, value) in numbers { try encode(value, forKey: SkinDataKey(name)) }
    }
}

extension KeyedDecodingContainer where Key == SkinDataKey {
    func string(_ name: String) throws -> String { try decode(String.self, forKey: SkinDataKey(name)) }
    func color(_ name: String) throws -> HexColor { try decodeColor(forKey: SkinDataKey(name)) }
    func number(_ name: String) throws -> Double { try decode(Double.self, forKey: SkinDataKey(name)) }
}
