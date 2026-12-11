import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A picture as a page needs it: a JPEG whose pixels are the right way up and no larger than a 300 dpi letter page.
enum UprightPicture {
    /// The longest side a picture keeps, in pixels: 11 inches at 300 dpi.
    static let maximumPixelSide = 3300
    /// JPEG quality: Chronicle Keeper's scans used it, and a form stays readable at it.
    static let compressionQuality = 0.8

    /// The picture in `data`, upright and capped at `maximumPixelSide`, as a JPEG; nil when it isn't a picture
    /// ImageIO can read.
    static func jpeg(from data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0,
              let longerSide = longerSide(of: source)
        else { return nil }
        // The thumbnail applies the EXIF orientation and the size cap in one step; it never scales up.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: min(longerSide, maximumPixelSide)
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return jpeg(of: image)
    }

    /// The JPEG of an image whose pixels are already upright.
    static func jpeg(of image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        let options = [kCGImageDestinationLossyCompressionQuality: compressionQuality] as CFDictionary
        CGImageDestinationAddImage(destination, image, options)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    /// The longer side of the source's first picture as stored, in pixels.
    private static func longerSide(of source: CGImageSource) -> Int? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0
        else { return nil }
        return max(width, height)
    }
}
