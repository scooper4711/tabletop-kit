import SwiftUI

/// The background of a screen, or the app's own when the skin has none.
public struct SkinBackground<Flat: View>: View {
    private let flat: Flat
    @Environment(\.skin) private var skin

    public init(@ViewBuilder flat: () -> Flat) {
        self.flat = flat()
    }

    public var body: some View {
        if let face = skin.face(.background) {
            SkinFaceView(face.layers)
        } else {
            flat
        }
    }
}
