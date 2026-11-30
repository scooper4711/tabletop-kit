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
}
