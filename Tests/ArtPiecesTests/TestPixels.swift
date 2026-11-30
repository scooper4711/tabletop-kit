import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// One pixel's color and alpha, from 0 to 255, its color without alpha multiplied in.
struct Pixel {
    let red: Int
    let green: Int
    let blue: Int
    let alpha: Int

    init(_ red: Int, _ green: Int, _ blue: Int, _ alpha: Int) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

/// An image of equal columns, one per pixel given.
func columns(_ pixels: [Pixel], width: Int = 1, height: Int = 4) throws -> CGImage {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let context = CGContext(data: nil, width: pixels.count * width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw CocoaError(.featureUnsupported) }
    for (index, pixel) in pixels.enumerated() {
        let values = [pixel.red, pixel.green, pixel.blue, pixel.alpha].map { CGFloat($0) / 255 }
        context.setFillColor(CGColor(colorSpace: space, components: values)!)
        context.fill(CGRect(x: index * width, y: 0, width: width, height: height))
    }
    guard let image = context.makeImage() else { throw CocoaError(.featureUnsupported) }
    return image
}

/// The pixel at a column of an image's first row, in sRGB, premultiplied as stored.
func stored(_ image: CGImage, column: Int) -> Pixel {
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    bytes.withUnsafeMutableBytes { buffer in
        let context = CGContext(data: buffer.baseAddress, width: image.width, height: image.height,
                                bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    let values = bytes[(column * 4)..<(column * 4 + 4)].map(Int.init)
    return Pixel(values[0], values[1], values[2], values[3])
}

func readPNG(_ url: URL) -> CGImage? {
    CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
}

func writePNG(_ image: CGImage, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { throw CocoaError(.fileWriteUnknown) }
    CGImageDestinationAddImage(file, image, nil)
    CGImageDestinationFinalize(file)
}
