import CoreGraphics
import Foundation

/// Recolors a painted piece by its shading. The shading is made once, as the art is copied; the app lays it over any
/// color.
public enum ArtShading {
    /// Pixels fainter than this don't count toward a piece's average brightness.
    private static let faintest = 0.16
    /// How far from the average brightness the shading goes, as factors of it.
    private static let factors = 0.25...1.9

    /// The image's shading in grays: each pixel's brightness relative to the image's average, which becomes mid gray.
    /// Alpha is kept. Nil when the image can't be drawn.
    public static func shading(of image: CGImage) -> CGImage? {
        guard let source = Pixels(image) else { return nil }
        let mean = max(meanBrightness(of: source), 0.004)
        return source.mapped { pixel in
            let gray = min(max(brightness(pixel) / mean, factors.lowerBound), factors.upperBound) * 0.5
            return SIMD3(repeating: gray)
        }
    }

    /// A shading in a color: the color where the shading is opaque, with the shading over it in overlay. Mid gray
    /// leaves the color as it is, darker shades it and lighter lifts it toward white. Nil when it can't be drawn.
    public static func tinted(_ shading: CGImage, with color: HexColor) -> CGImage? {
        let base = SIMD3(color.components)
        return Pixels(shading)?.mapped { pixel in
            SIMD3(overlay(base.x, pixel.x), overlay(base.y, pixel.y), overlay(base.z, pixel.z))
        }
    }

    private static func overlay(_ base: Double, _ shade: Double) -> Double {
        base < 0.5 ? 2 * base * shade : 1 - 2 * (1 - base) * (1 - shade)
    }

    private static func meanBrightness(of pixels: Pixels) -> Double {
        var sum = 0.0
        var count = 0.0
        pixels.forEach { color, alpha in
            guard alpha > faintest else { return }
            sum += brightness(color)
            count += 1
        }
        return sum / max(count, 1)
    }

    private static func brightness(_ color: SIMD3<Double>) -> Double {
        0.299 * color.x + 0.587 * color.y + 0.114 * color.z
    }
}
