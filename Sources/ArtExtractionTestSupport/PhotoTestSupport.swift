import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A plain photo as a JPEG, `width` by `height` pixels as stored. A turned one says that the camera lay on its side
/// (EXIF orientation 6), so upright it is `height` by `width`.
public func photo(width: Int, height: Int, isTurned: Bool = false) -> Data {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.setFillColor(CGColor(srgbRed: 0.7, green: 0.3, blue: 0.2, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let data = NSMutableData()
    let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)!
    let properties = [kCGImagePropertyOrientation: isTurned ? 6 : 1] as CFDictionary
    CGImageDestinationAddImage(destination, context.makeImage()!, properties)
    CGImageDestinationFinalize(destination)
    return data as Data
}

/// An image's size in pixels.
public func pixelSize(_ image: CGImage) -> CGSize { CGSize(width: image.width, height: image.height) }
