import ArtPieces
import Foundation

/// How well one color reads on another.
public enum Contrast {
    /// What text needs to be readable (WCAG AA).
    public static let readable = 4.5

    /// WCAG's contrast ratio of two colors, from 1 (the same) to 21 (black on white), in either order.
    public static func ratio(_ first: HexColor, _ second: HexColor) -> Double {
        let lights = [luminance(first), luminance(second)].sorted()
        return (lights[1] + 0.05) / (lights[0] + 0.05)
    }

    static func luminance(_ color: HexColor) -> Double {
        zip([0.2126, 0.7152, 0.0722], color.components.map(linear)).map(*).reduce(0, +)
    }

    private static func linear(_ component: Double) -> Double {
        component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
    }
}
