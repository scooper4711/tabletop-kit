/// An opaque sRGB color written as 0xRRGGBB.
public struct HexColor: Sendable, Hashable, ExpressibleByIntegerLiteral {
    public let value: UInt32

    public init(_ value: UInt32) {
        self.value = value & 0xFFFFFF
    }

    public init(integerLiteral value: UInt32) {
        self.init(value)
    }

    /// Red, green and blue, each from 0 to 1.
    public var components: [Double] {
        [16, 8, 0].map { Double((value >> $0) & 0xFF) / 255 }
    }

    /// The color darker or brighter: each channel multiplied. Brightening stops before its hue and the shading over it
    /// are lost in white, and a color brighter than that stays as it is.
    public func scaled(by factor: Double) -> HexColor {
        let brightest = max(components.max() ?? 0, 0.001)
        let limited = min(max(factor, 0), max(1, 0.9 / brightest))
        return HexColor(components.reduce(0) { value, component in
            value << 8 | UInt32((min(component * limited, 1) * 255).rounded())
        })
    }
}
