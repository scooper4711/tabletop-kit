import CoreGraphics
import Foundation

// Core Graphics exposes every PDF object as the same untyped `OpaquePointer`.
// These wrappers give each kind its own type and optional-returning accessors.
//
// Public is what the apps use. The rest is for the kit's own targets.

public struct PDFObject {
    package let ref: CGPDFObjectRef

    public init(ref: CGPDFObjectRef) {
        self.ref = ref
    }

    public var integer: Int? {
        var value: CGPDFInteger = 0
        return CGPDFObjectGetValue(ref, .integer, &value) ? Int(value) : nil
    }

    /// Integers convert too; Core Graphics widens them when a real is requested.
    package var number: CGFloat? {
        var value: CGPDFReal = 0
        return CGPDFObjectGetValue(ref, .real, &value) ? value : nil
    }

    public var bool: Bool? {
        var value: CGPDFBoolean = 0
        return CGPDFObjectGetValue(ref, .boolean, &value) ? value != 0 : nil
    }

    public var name: String? {
        var value: UnsafePointer<CChar>?
        guard CGPDFObjectGetValue(ref, .name, &value), let value else { return nil }
        return String(cString: value)
    }

    public var array: PDFArray? {
        var value: CGPDFArrayRef?
        guard CGPDFObjectGetValue(ref, .array, &value), let value else { return nil }
        return PDFArray(ref: value)
    }

    public var dictionary: PDFDictionary? {
        var value: CGPDFDictionaryRef?
        guard CGPDFObjectGetValue(ref, .dictionary, &value), let value else { return nil }
        return PDFDictionary(ref: value)
    }

    public var stream: PDFStream? {
        var value: CGPDFStreamRef?
        guard CGPDFObjectGetValue(ref, .stream, &value), let value else { return nil }
        return PDFStream(ref: value)
    }

    /// The bytes of a string object.
    public var bytes: Data? {
        var value: CGPDFStringRef?
        guard CGPDFObjectGetValue(ref, .string, &value), let value,
              let pointer = CGPDFStringGetBytePtr(value) else { return nil }
        return Data(bytes: pointer, count: CGPDFStringGetLength(value))
    }
}

public struct PDFArray {
    package let ref: CGPDFArrayRef

    package init(ref: CGPDFArrayRef) {
        self.ref = ref
    }

    public var count: Int { CGPDFArrayGetCount(ref) }

    public var numbers: [CGFloat] { (0..<count).compactMap { self[$0]?.number } }

    public subscript(index: Int) -> PDFObject? {
        var object: CGPDFObjectRef?
        guard index < count, CGPDFArrayGetObject(ref, index, &object), let object else { return nil }
        return PDFObject(ref: object)
    }
}

public struct PDFDictionary: Hashable {
    public let ref: CGPDFDictionaryRef

    public init(ref: CGPDFDictionaryRef) {
        self.ref = ref
    }

    /// Returns the value under the first key present. Inline images abbreviate their keys
    /// (`W` for `Width`), so callers pass every spelling.
    public func object(_ keys: String...) -> PDFObject? {
        for key in keys {
            var object: CGPDFObjectRef?
            if CGPDFDictionaryGetObject(ref, key, &object), let object { return PDFObject(ref: object) }
        }
        return nil
    }
}

public struct PDFStream: Hashable {
    public let ref: CGPDFStreamRef

    public init(ref: CGPDFStreamRef) {
        self.ref = ref
    }

    public var dictionary: PDFDictionary? { CGPDFStreamGetDictionary(ref).map(PDFDictionary.init) }

    /// The stream's bytes with every filter Core Graphics understands already removed.
    /// JPEG and JPEG 2000 payloads are returned still encoded, as `format` reports.
    public func data() -> (bytes: CFData, format: CGPDFDataFormat)? {
        var format = CGPDFDataFormat.raw
        guard let bytes = CGPDFStreamCopyData(ref, &format) else { return nil }
        return (bytes, format)
    }
}
