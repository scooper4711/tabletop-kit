import ArtPieces
import SwiftUI

/// A view with a slot's face, or the app's own drawing when the skin has no face there.
struct SkinFaced<Content: View, Flat: View>: View {
    let slot: SkinSlot
    let tint: SkinTint
    let content: Content
    let flat: Flat
    @Environment(\.skin) private var skin

    var body: some View {
        if let face = skin.face(slot) {
            content.modifier(SkinPaint(face: face, tint: tint))
        } else {
            flat
        }
    }
}

/// Paints a face around a view. It is all background and overlay, so the view measures what it did.
struct SkinPaint: ViewModifier {
    let face: SkinFace
    let tint: SkinTint

    func body(content: Content) -> some View {
        content
            .modifier(SkinInked(face: face.tinted(tint)))
            .modifier(SkinCut(shape: face.shape))
            .background {
                SkinFaceView(face.layers, tint: tint)
                    .ignoresSafeArea(.container, edges: face.runsUnderSafeArea ? .all : [])
            }
            .overlay { SkinFaceView(face.front, tint: tint) }
            .overlay { if let frame = face.frame { SkinFrameView(frame: frame) } }
            .overlay { SkinOutline(face: face.tinted(tint)) }
    }
}

/// Gives a view a face's ink, and the color scheme that ink needs, whichever the device is in.
struct SkinInked: ViewModifier {
    let face: SkinFace

    func body(content: Content) -> some View {
        content
            // One level only: macOS fills a bordered button or a pop-up with the second, under text in the first.
            .foregroundStyle(face.ink.primary.color)
            .tint(face.ink.accent.color)
            .modifier(SkinTextShadow(isShadowed: face.isTextShadowed))
            .environment(\.colorScheme, face.colorScheme)
            .environment(\.skinInk, face.ink)
    }
}

/// A thin dark shadow under text. Without one there is no effect at all, not a clear one: a panel may hold a web view
/// or a whole page, which an effect would draw offscreen first.
struct SkinTextShadow: ViewModifier {
    let isShadowed: Bool

    func body(content: Content) -> some View {
        if isShadowed {
            content.shadow(color: .black.opacity(0.6), radius: 0.5, y: 1)
        } else {
            content
        }
    }
}

/// With Increase Contrast, a face gets an outline in its ink.
struct SkinOutline: View {
    let face: SkinFace
    @Environment(\.colorSchemeContrast) private var contrast

    /// The shape its content is cut to, or else the one its plate is.
    private var outline: SkinShape {
        face.shape == .rectangle ? face.layers.first?.cut ?? .rectangle : face.shape
    }

    var body: some View {
        if contrast == .increased, !face.layers.isEmpty {
            SkinContentShape(shape: outline)
                .stroke(face.ink.primary.color, lineWidth: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// Cuts content to a face's shape. A rectangle cuts nothing off: shadows and focus rings may reach past it.
struct SkinCut: ViewModifier {
    let shape: SkinShape

    func body(content: Content) -> some View {
        if shape == .rectangle {
            content
        } else {
            content.clipShape(SkinContentShape(shape: shape))
        }
    }
}

/// A face's outline.
struct SkinContentShape: InsettableShape {
    let shape: SkinShape
    var inset: CGFloat = 0

    func inset(by amount: CGFloat) -> SkinContentShape {
        SkinContentShape(shape: shape, inset: inset + amount)
    }

    func path(in frame: CGRect) -> Path {
        let rect = frame.insetBy(dx: inset, dy: inset)
        switch shape {
        case .rectangle: return Path(rect)
        case .circle: return Path(ellipseIn: rect)
        case .hexagon:
            return polygon([(0.5, 0), (1, 0.25), (1, 0.75), (0.5, 1), (0, 0.75), (0, 0.25)], in: rect)
        case .plate:
            let point = min(rect.height * 0.3, rect.width * 0.4) / max(rect.width, 1)
            return polygon([(0, 0.5), (point, 0), (1 - point, 0), (1, 0.5), (1 - point, 1), (point, 1)], in: rect)
        case .banner:
            // Turnkeeper's `StripOutline` draws its edge on this same cut: change both together (tabletop-kit#188).
            let slope = min(rect.height * 0.2, rect.width * 0.4) / max(rect.width, 1)
            return polygon([(0, 0), (1, 0), (1 - slope, 1), (slope, 1)], in: rect)
        }
    }

    /// Its corners, as fractions of the rectangle.
    private func polygon(_ corners: [(CGFloat, CGFloat)], in rect: CGRect) -> Path {
        Path { path in
            path.addLines(corners.map { CGPoint(x: rect.minX + rect.width * $0.0, y: rect.minY + rect.height * $0.1) })
            path.closeSubpath()
        }
    }
}
