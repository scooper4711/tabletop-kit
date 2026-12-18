import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Tells whether the view a capture is attached to still presents something, such as a picker that is closing.
@MainActor
protocol PresentationHost: AnyObject {
    /// True from the moment a view controller is presented over the view until its dismissal has finished.
    var isPresenting: Bool { get }
}

/// A drop: nothing was presented to take it.
@MainActor
final class NothingPresented: PresentationHost {
    var isPresenting: Bool { false }
}

/// Waits until a host presents nothing, so an alert or sheet the app presents next isn't dropped. SwiftUI's photo
/// and file pickers say when they are asked to close, not when they have gone (tabletop-kit#186).
struct PresentationWait {
    var interval = Duration.milliseconds(50)
    /// After this long the document is handed over anyway: late is better than lost, for instance when the app
    /// presents something of its own over the same view.
    var limit = Duration.seconds(3)

    @MainActor
    func untilClosed(_ host: PresentationHost) async {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: limit)
        while !Task.isCancelled, host.isPresenting, clock.now < deadline {
            try? await clock.sleep(for: interval)
        }
    }
}

/// The view controller a capture's pickers are presented from, found through an invisible one placed beside the
/// view. UIKit keeps `presentedViewController` until a dismissal has finished, and it answers for the ancestors too.
/// On the Mac the file panel has closed by the time its result arrives, so it presents nothing.
@MainActor
final class PresentationAnchor: PresentationHost {
    #if os(iOS)
    weak var controller: UIViewController?

    var isPresenting: Bool { controller?.presentedViewController != nil }
    #else
    var isPresenting: Bool { false }
    #endif
}

#if os(iOS)
/// Places a `PresentationAnchor`'s view controller in the view hierarchy.
struct PresentationAnchorView: UIViewControllerRepresentable {
    let anchor: PresentationAnchor

    func makeUIViewController(context _: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.isUserInteractionEnabled = false
        anchor.controller = controller
        return controller
    }

    func updateUIViewController(_ controller: UIViewController, context _: Context) {
        anchor.controller = controller
    }
}
#endif
