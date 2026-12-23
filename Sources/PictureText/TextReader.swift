import CoreGraphics
import Foundation
import Vision

/// A line of text found in a picture.
public struct TextLine: Equatable, Sendable {
    public let text: String
    /// How sure the system is of the text, from 0 to 1.
    public let confidence: Double
    /// Where the line is, in fractions of the picture from its top left.
    public let box: CGRect

    public init(text: String, confidence: Double, box: CGRect) {
        self.text = text
        self.confidence = confidence
        self.box = box
    }
}

/// Finds the lines of text in a picture with the system's text recognition, handwriting included, on this device.
///
/// It holds none of the threads Swift concurrency shares while it reads. Vision's older `VNImageRequestHandler.perform`
/// does, and never returns when as many reads as there are such threads run at once (#242).
public struct TextReader: Sendable {
    private let languages: [Locale.Language]

    /// - Parameter languages: The languages to expect, the likeliest first; empty for the system's default.
    public init(languages: [Locale.Language] = []) {
        self.languages = languages
    }

    /// The lines of text in `image`, in the order the system reports them, as they were recognized: language
    /// correction would turn a number or a code into a word.
    ///
    /// Throws `CancellationError` as soon as the task is canceled, also in the middle of a picture, and Vision's own
    /// error when the picture can't be read.
    public func lines(in image: CGImage) async throws -> [TextLine] {
        try Task.checkCancellation()
        do {
            return try await request.perform(on: image).compactMap(Self.line)
        } catch VisionError.requestCancelled {
            throw CancellationError()
        }
    }

    private var request: RecognizeTextRequest {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        // As Vision's older request has it. This one expects text of 1/32 of the picture's height unless told
        // otherwise, and then misses or misreads other lines on a scanned page.
        request.minimumTextHeightFraction = 0
        if !languages.isEmpty { request.recognitionLanguages = languages }
        return request
    }

    /// Vision measures from the bottom of the picture; a line's box measures from the top.
    private static func line(_ observation: RecognizedTextObservation) -> TextLine? {
        guard let best = observation.topCandidates(1).first else { return nil }
        let box = observation.boundingBox.cgRect
        return TextLine(text: best.string, confidence: Double(best.confidence),
                        box: CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height))
    }
}
