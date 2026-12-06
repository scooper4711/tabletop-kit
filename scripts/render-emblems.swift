// Renders the Society emblems (scripts/emblems/*.svg) as OrganizedPlay's template PNGs, 80 points high at 1x, 2x
// and 3x. An app scales them down to the text's size; 80 points at 3x stays sharp at the largest accessibility size.
// They're PNGs rather than an asset catalog: in the store build's tests on the hosted runner (Xcode 26.6), the Mac
// didn't find the emblems in this package's catalog of SVG image sets.
// Usage: swift scripts/render-emblems.swift   (from the kit's root). Moved from Field Guide (tabletop-kit#154).
import AppKit

let height = 80.0
let resources = "Sources/OrganizedPlay/Resources"

for system in ["pf2e", "sf2e"] {
    let name = "organized-play-\(system)"
    guard let emblem = NSImage(contentsOf: URL(fileURLWithPath: "scripts/emblems/\(name).svg")) else {
        fatalError("Reading scripts/emblems/\(name).svg failed")
    }
    let width = (height * emblem.size.width / emblem.size.height).rounded()
    for scale in [1, 2, 3] {
        let suffix = scale == 1 ? "" : "@\(scale)x"
        write(emblem, width: Int(width) * scale, height: Int(height) * scale, to: "\(resources)/\(name)\(suffix).png")
    }
}

/// Draws the emblem into a bitmap of exactly these pixels, black on transparent, and saves it as a PNG.
func write(_ emblem: NSImage, width: Int, height: Int, to path: String) {
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
    else { fatalError("Drawing \(path) failed") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    emblem.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else { fatalError("Encoding \(path) failed") }
    do { try png.write(to: URL(fileURLWithPath: path)) } catch { fatalError("Writing \(path) failed: \(error)") }
}
