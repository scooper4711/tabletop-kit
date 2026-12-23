import CoreGraphics
import CoreText
import Foundation
import Vision

/// Whether text recognition works on this machine: it reads back a number it has just drawn. Some virtual machines find
/// nothing in any picture, so a test that reads one is skipped only where it can't pass:
/// `@Suite(.enabled("Text recognition doesn't work on this machine") { await canReadPictures() })`.
///
/// It asks Vision itself, not `TextReader`, so a broken reader fails its tests instead of skipping them.
public func canReadPictures() async -> Bool {
    let number = "123456"
    guard let picture = drawnPicture(of: [number]) else { return false }
    var request = RecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    let found = (try? await request.perform(on: picture)) ?? []
    return found.contains { $0.topCandidates(1).first?.string.contains(number) == true }
}

/// A white picture, 800 pixels wide, with the lines from its top, 100 pixels apart.
package func drawnPicture(of lines: [String], height: CGFloat = 400, fontSize: CGFloat = 48) -> CGImage? {
    let size = CGSize(width: 800, height: height)
    let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    guard let context else { return nil }
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fill(CGRect(origin: .zero, size: size))
    let font = CTFontCreateWithName("Helvetica" as CFString, fontSize, nil)
    for (index, text) in lines.enumerated() {
        let attributes = [NSAttributedString.Key(kCTFontAttributeName as String): font]
        context.textPosition = CGPoint(x: 80, y: size.height - 80 - CGFloat(index) * 100)
        CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes)), context)
    }
    return context.makeImage()
}
