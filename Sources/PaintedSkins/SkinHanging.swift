import SwiftUI

/// A level on a pennant (Parchment) or a hexagon (Starship), from -1 to 25. Without a face it is the app's own drawing.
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
            .padding(.bottom, skin.id == .parchment ? 12 : 0)
            .frame(width: 64, height: 74)
            .modifier(SkinPaint(face: face, tint: .standard))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Level \(level)")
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
            VStack(spacing: 1) {
                symbol.frame(height: 40)
                Text(words.number).font(.title2.bold()).monospacedDigit()
                Text(words.name).font(.caption2.bold()).multilineTextAlignment(.center).lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(words.status).font(.caption2.bold())
            }
            .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 22)
            .frame(width: 140, height: 160)
            .modifier(SkinPaint(face: face, tint: .standard))
            .accessibilityElement(children: .combine)
        } else {
            flat
        }
    }
}
