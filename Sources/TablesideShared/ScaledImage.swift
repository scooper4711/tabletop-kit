import CoreGraphics
import Foundation
import ImageIO

/// A picture read no larger than it's needed: upright, as its EXIF orientation says, with at most `maxPixels` on its
/// longer side, and never scaled up. Nil when there is no picture to read.
///
/// It reads and scales on the calling thread and keeps nothing: a view calls it off the main thread and has its own
/// cache.
public enum ScaledImage {
    /// The picture in a file.
    public static func image(at file: URL, maxPixels: Int) -> CGImage? {
        CGImageSourceCreateWithURL(file as CFURL, nil).flatMap { image(from: $0, maxPixels: maxPixels) }
    }

    /// The picture in a file's data.
    public static func image(from data: Data, maxPixels: Int) -> CGImage? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap { image(from: $0, maxPixels: maxPixels) }
    }

    /// The source's first picture.
    public static func image(from source: CGImageSource, maxPixels: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
