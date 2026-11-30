import CoreGraphics
import SwiftUI
import Testing
@testable import PaintedSkins

@Suite("Fitting a piece to a view")
struct SkinSliceTests {
    let piece = CGSize(width: 400, height: 100)

    func slice(_ view: CGSize, tallest: CGFloat = .infinity, caps: SkinLayer.Caps = .all(0.3)) -> SkinSlice {
        SkinSlice(piece: piece, view: view, layer: SkinLayer(.piece("piece"), caps: caps, tallest: tallest))
    }

    @Test("A piece is as tall as its view, with caps in proportion")
    func fits() {
        #expect(slice(CGSize(width: 500, height: 50)) == slice(CGSize(width: 900, height: 50)))
        let fitted = slice(CGSize(width: 500, height: 50))
        #expect(fitted.scale == 2 && fitted.caps == CGSize(width: 15, height: 15))
    }

    @Test("Past the maximum scale only the middle grows")
    func tallest() {
        #expect(slice(CGSize(width: 500, height: 2000), tallest: 50).caps == CGSize(width: 15, height: 15))
    }

    @Test("In a narrow view the caps shrink rather than meet")
    func narrow() {
        let view = CGSize(width: 20, height: 50)
        #expect(2 * slice(view).caps.width < view.width)
        #expect(slice(view, caps: .init(horizontal: 0, vertical: 0.2)).caps.width == 0)
    }

    @Test("A view without size has no caps to speak of")
    func empty() {
        #expect(slice(.zero).caps.width < 0.1 && slice(.zero).scale.isFinite)
    }

    @Test("Shapes fill their space")
    func shapes() {
        let rect = CGRect(x: 0, y: 0, width: 40, height: 60)
        for shape in [SkinShape.rectangle, .circle, .hexagon] {
            #expect(SkinContentShape(shape: shape).path(in: rect).boundingRect == rect)
        }
        #expect(!SkinContentShape(shape: .hexagon).path(in: rect).contains(CGPoint(x: 1, y: 1)))
    }

    @Test("A gauge's part stays between nothing and all")
    @MainActor func gauge() {
        #expect([(5, 10), (-1, 10), (20, 10), (3, 0)].map { SkinGauge<EmptyView>.part($0.0, of: $0.1) }
            == [0.5, 0, 1, 0])
    }
}
