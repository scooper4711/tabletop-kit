import CoreGraphics
import Foundation

/// The operands of the operator being handled. They pop in reverse order, so each accessor
/// takes the last remaining operand(s).
public struct PDFOperands {
    package let scanner: CGPDFScannerRef

    public init(scanner: CGPDFScannerRef) {
        self.scanner = scanner
    }

    package func number() -> CGFloat? {
        var value: CGPDFReal = 0
        return CGPDFScannerPopNumber(scanner, &value) ? value : nil
    }

    /// Pops up to `count` numbers and returns them in the order they were written.
    package func numbers(count: Int = .max) -> [CGFloat] {
        var values: [CGFloat] = []
        while values.count < count, let value = number() { values.append(value) }
        return values.reversed()
    }

    public func matrix() -> CGAffineTransform? {
        let values = numbers(count: 6)
        guard values.count == 6 else { return nil }
        return CGAffineTransform(a: values[0], b: values[1], c: values[2], d: values[3], tx: values[4], ty: values[5])
    }

    package func name() -> String? {
        var value: UnsafePointer<CChar>?
        guard CGPDFScannerPopName(scanner, &value), let value else { return nil }
        return String(cString: value)
    }

    package func string() -> Data? {
        var value: CGPDFStringRef?
        guard CGPDFScannerPopString(scanner, &value), let value, let bytes = CGPDFStringGetBytePtr(value)
        else { return nil }
        return Data(bytes: bytes, count: CGPDFStringGetLength(value))
    }
}
