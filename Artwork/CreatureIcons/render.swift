// Renders the creature icons (Artwork/CreatureIcons/*.svg) as CreatureIcons' template PNGs, 64 points square at 1x,
// 2x and 3x: larger than any place an app shows them at. PNGs for the reason render-emblems.swift gives.
// Not in scripts/: the release train refuses to run while that folder differs from main.
// Usage: swift Artwork/CreatureIcons/render.swift   (from the kit's root)
import AppKit

let points = 64
let drawings = URL(fileURLWithPath: "Artwork/CreatureIcons")
let resources = "Sources/CreatureIcons/Resources"

for file in try FileManager.default.contentsOfDirectory(at: drawings, includingPropertiesForKeys: nil)
where file.pathExtension == "svg" {
    guard let drawing = NSImage(contentsOf: file) else { fatalError("Reading \(file.path) failed") }
    let name = "creature-" + file.deletingPathExtension().lastPathComponent
    for scale in [1, 2, 3] {
        let suffix = scale == 1 ? "" : "@\(scale)x"
        try write(drawing, side: points * scale, to: "\(resources)/\(name)\(suffix).png")
    }
}

/// Draws the drawing into a square bitmap of exactly these pixels, black on transparent, and saves it as a PNG.
func write(_ drawing: NSImage, side: Int, to path: String) throws {
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
                                        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
    else { fatalError("Drawing \(path) failed") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    drawing.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else { fatalError("Encoding \(path) failed") }
    try png.write(to: URL(fileURLWithPath: path))
}
