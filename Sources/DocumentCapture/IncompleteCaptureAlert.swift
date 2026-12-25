import SwiftUI

/// Asks what to do with a capture that lacks something chosen, or says that nothing could be read (R2.7).
struct IncompleteCaptureAlert: ViewModifier {
    /// The capture asked about; nil while there is no question.
    @Binding var incomplete: IncompleteCapture?
    let onKeep: @MainActor (CapturedDocument) -> Void

    func body(content: Content) -> some View {
        content.alert(incomplete?.title ?? "", isPresented: isAsking, presenting: incomplete) {
            Self.buttons(for: $0, onKeep: onKeep)
        } message: { Text($0.advice) }
    }

    var isAsking: Binding<Bool> {
        Binding { incomplete != nil } set: { isShown in if !isShown { incomplete = nil } }
    }

    /// Keep and Cancel when there is something to keep, else OK. Cancel and OK only close the alert.
    @ViewBuilder
    static func buttons(
        for incomplete: IncompleteCapture, onKeep: @escaping @MainActor (CapturedDocument) -> Void
    ) -> some View {
        if let document = incomplete.document {
            Button(incomplete.keepTitle) { onKeep(document) }.accessibilityIdentifier("captureKeep")
            Button("Cancel", role: .cancel) {}.accessibilityIdentifier("captureCancel")
        } else {
            Button("OK", role: .cancel) {}.accessibilityIdentifier("captureOK")
        }
    }
}
