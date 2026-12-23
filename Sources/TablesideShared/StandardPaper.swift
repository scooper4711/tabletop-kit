import CoreGraphics

/// A paper size to pick where there is no Page Setup (the iPad and the iPhone). Apps store the raw values.
public enum StandardPaper: String, CaseIterable, Identifiable, Sendable {
    case letter, legal, a4, a3, tabloid

    /// What fits most AirPrint printers: their unprintable border is 1/4 in or less.
    public static let defaultMarginInches: CGFloat = 0.25

    private static let pointsPerInch: CGFloat = 72

    /// The paper of this size, to within a point on each side; nil when none is. `size` is portrait: a landscape
    /// size matches no paper.
    public init?(matching size: CGSize) {
        let match = Self.allCases.first {
            abs($0.size.width - size.width) < 1 && abs($0.size.height - size.height) < 1
        }
        guard let match else { return nil }
        self = match
    }

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .letter: "US Letter"
        case .legal: "US Legal"
        case .a4: "A4"
        case .a3: "A3"
        case .tabloid: "Tabloid"
        }
    }

    /// The paper's size in points, portrait.
    public var size: CGSize {
        switch self {
        case .letter: CGSize(width: 612, height: 792)
        case .legal: CGSize(width: 612, height: 1008)
        case .a4: CGSize(width: 595.28, height: 841.89)
        case .a3: CGSize(width: 841.89, height: 1190.55)
        case .tabloid: CGSize(width: 792, height: 1224)
        }
    }

    /// The part of the paper inside a margin of `marginInches` on every side, in points from the bottom left.
    public func printableRect(marginInches: CGFloat = Self.defaultMarginInches) -> CGRect {
        let margin = marginInches * Self.pointsPerInch
        return CGRect(origin: .zero, size: size).insetBy(dx: margin, dy: margin)
    }

    /// The paper the user's region most likely uses: US Letter in the US and Canada and the other Letter
    /// countries, A4 elsewhere.
    public static func regionalDefault(regionCode: String?) -> StandardPaper {
        let letterRegions: Set = ["US", "CA", "MX", "PH", "CL", "CO", "VE", "GT", "CR", "PA", "DO", "SV", "NI", "PR"]
        return regionCode.map(letterRegions.contains) == true ? .letter : .a4
    }
}
