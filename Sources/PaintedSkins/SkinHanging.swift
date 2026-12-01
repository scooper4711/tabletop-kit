import SwiftUI

/// A level on a pennant (Parchment) or a hexagon (Starship), from -1 to 25. Without a face it is the app's
/// own drawing, which is also what VoiceOver reads. Taps go outside it.
public struct SkinLevel<Flat: View>: View {
    private let level: Int
    private let flat: Flat
    @Environment(\.skin) private var skin

    public init(_ level: Int, @ViewBuilder flat: () -> Flat) {
        self.level = level
        self.flat = flat()
    }

    public var body: some View {
        if let face = skin.face(.level) {
            VStack(spacing: -2) {
                Text("LEVEL").font(.system(size: 9, weight: .bold)).foregroundStyle(face.ink.secondary.color)
                Text("\(level)").font(.system(size: 28, weight: .heavy)).monospacedDigit().minimumScaleFactor(0.6)
            }
            .padding(.bottom, face.contentOffset * 2)
            .frame(width: 64, height: 74)
            .modifier(SkinPaint(face: face, tint: .standard))
            .accessibilityRepresentation { flat }
        } else {
            flat
        }
    }
}

/// The words on a standing's banner or plate.
public struct SkinStandingWords: Sendable, Equatable {
    public var number: String
    public var name: String
    public var status: String

    public init(number: String, name: String, status: String = "") {
        self.number = number
        self.name = name
        self.status = status
    }
}

/// What a character stands for: a symbol, a number, a name and what it has earned, on a banner (Parchment) or a plate
/// (Starship).
///
/// It takes the width offered, from 88 to 118 points, and its words shrink with it: an app scrolls or wraps a row that
/// doesn't fit. VoiceOver reads the flat drawing. Taps go outside it.
public struct SkinStanding<Symbol: View, Flat: View>: View {
    private let words: SkinStandingWords
    private let slot: SkinSlot
    private let symbol: Symbol
    private let flat: Flat
    @Environment(\.skin) private var skin

    /// `position` is its place in the row: the banners' colors alternate.
    public init(_ words: SkinStandingWords, position: Int, @ViewBuilder symbol: () -> Symbol,
                @ViewBuilder flat: () -> Flat) {
        self.words = words
        slot = position.isMultiple(of: 2) ? .standing : .standingAlternate
        self.symbol = symbol()
        self.flat = flat()
    }

    public var body: some View {
        if let face = skin.face(slot) {
            Color.clear
                .aspectRatio(118 / 142, contentMode: .fit)
                .frame(minWidth: 88, idealWidth: 118, maxWidth: 118)
                .overlay { GeometryReader { contents(face, scale: $0.size.width / 118) } }
                .modifier(SkinPaint(face: face, tint: .standard))
                .accessibilityRepresentation { flat }
        } else {
            flat
        }
    }

    /// Laid out for the whole banner, and shrunk with it. Larger text than the banner holds shrinks too.
    private func contents(_ face: SkinFace, scale: CGFloat) -> some View {
        VStack(spacing: 1) {
            symbol.frame(height: 34)
            Text(words.number).font(.title3.bold()).monospacedDigit().lineLimit(1)
            Text(words.name).font(.caption2.bold()).multilineTextAlignment(.center).lineLimit(2)
            Text(words.status).font(.caption2.bold()).lineLimit(1)
        }
        .minimumScaleFactor(0.75)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.horizontal, 17)
        .padding(.bottom, face.contentOffset * 2)
        .frame(width: 118, height: 142)
        .scaleEffect(scale, anchor: .topLeading)
    }
}
