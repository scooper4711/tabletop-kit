import ArtPieces
import SwiftUI

/// How a gauge is drawn.
public struct SkinGaugeLook: Sendable, Equatable {
    /// Whether its fill is the one that warns.
    public var isAlarming: Bool
    /// The fill's color, where the skin's fill takes one.
    public var tint: SkinTint
    /// Where to draw marks, from 0 at its start to 1 at its end.
    public var marks: [Double]

    public init(isAlarming: Bool = false, tint: SkinTint = .standard, marks: [Double] = []) {
        self.isAlarming = isAlarming
        self.tint = tint
        self.marks = marks
    }

    var fill: SkinSlot { isAlarming ? .gaugeFillAlarming : .gaugeFill }
}

/// How full something is. The app's own drawing, such as a `ProgressView`, gives its size, and what VoiceOver says of
/// it, in every skin. Painted, it takes no clicks: a plain button with a gauge in its label needs
/// `.contentShape(Rectangle())` on that label.
public struct SkinGauge<Flat: View>: View {
    private let part: Double
    private let look: SkinGaugeLook
    private let flat: Flat
    @Environment(\.skin) private var skin

    public init(value: Double, total: Double, look: SkinGaugeLook = SkinGaugeLook(),
                @ViewBuilder flat: () -> Flat) {
        part = Self.part(value, of: total)
        self.look = look
        self.flat = flat()
    }

    public var body: some View {
        if let track = skin.face(.gaugeTrack), let fill = skin.face(look.fill) {
            flat
                .hidden()
                .overlay { painted(track: track, fill: fill) }
                .accessibilityRepresentation { flat }
        } else {
            flat
        }
    }

    /// How much of `total` a value is, from 0 to 1; nothing of nothing is 0.
    static func part(_ value: Double, of total: Double) -> Double {
        total > 0 ? min(max(value / total, 0), 1) : 0
    }

    private func painted(track: SkinFace, fill: SkinFace) -> some View {
        GeometryReader { geometry in
            let edge = geometry.size.height * 0.15
            let inner = CGSize(width: max(geometry.size.width - 2 * edge, 0), height: geometry.size.height - 2 * edge)
            SkinFaceView(track.layers)
            if part > 0 {
                SkinFaceView(fill.layers, tint: look.tint)
                    .frame(width: inner.width * part, height: inner.height)
                    .offset(x: edge, y: edge)
            }
            SkinFaceView(skin.face(.gaugeEdge)?.layers ?? [])
            ForEach(look.marks, id: \.self) { mark in
                Rectangle().fill(.white.opacity(0.9))
                    .frame(width: 2, height: geometry.size.height)
                    .offset(x: edge + inner.width * mark - 1)
            }
        }
        .accessibilityHidden(true)
    }
}
