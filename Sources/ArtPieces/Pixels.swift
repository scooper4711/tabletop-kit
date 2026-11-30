import CoreGraphics
import Foundation

/// An image's pixels in sRGB, for recoloring it one pixel at a time.
struct Pixels {
    private let width: Int
    private let height: Int
    private let bytes: [UInt8]

    init?(_ image: CGImage) {
        width = image.width
        height = image.height
        var drawn = [UInt8](repeating: 0, count: width * height * 4)
        let size = CGRect(x: 0, y: 0, width: width, height: height)
        let isDrawn = drawn.withUnsafeMutableBytes { buffer in
            guard let context = Self.context(buffer.baseAddress, size: size) else { return false }
            context.draw(image, in: size)
            return true
        }
        guard isDrawn else { return nil }
        bytes = drawn
    }

    /// Calls `body` with each pixel's color, without its alpha multiplied in, and its alpha.
    func forEach(_ body: (SIMD3<Double>, Double) -> Void) {
        for index in stride(from: 0, to: bytes.count, by: 4) {
            let alpha = Double(bytes[index + 3]) / 255
            body(color(at: index, alpha: alpha), alpha)
        }
    }

    /// The image with each color replaced and alpha kept; nil when it can't be made.
    func mapped(_ transform: (SIMD3<Double>) -> SIMD3<Double>) -> CGImage? {
        var result = bytes
        for index in stride(from: 0, to: bytes.count, by: 4) {
            let alpha = Double(bytes[index + 3]) / 255
            let color = transform(color(at: index, alpha: alpha)) * alpha * 255
            for channel in 0..<3 {
                result[index + channel] = UInt8(min(max(color[channel], 0), 255).rounded())
            }
        }
        let size = CGRect(x: 0, y: 0, width: width, height: height)
        return result.withUnsafeMutableBytes { Self.context($0.baseAddress, size: size)?.makeImage() }
    }

    private func color(at index: Int, alpha: Double) -> SIMD3<Double> {
        guard alpha > 0 else { return .zero }
        let stored = SIMD3(Double(bytes[index]), Double(bytes[index + 1]), Double(bytes[index + 2]))
        return stored / (255 * alpha)
    }

    private static func context(_ data: UnsafeMutableRawPointer?, size: CGRect) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(data: data, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                         bytesPerRow: Int(size.width) * 4, space: space,
                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }
}
