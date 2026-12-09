import Foundation
import Vision

/// Whether Vision's text recognition works on this machine: it reads a word off a card front it has just drawn,
/// with the settings `CardNameReader` uses. On GitHub's macOS 27 virtual machines it finds nothing ("IOService
/// MatchingFailed for: AppleM2ScalerParavirtDriver"), so a test that reads text from a picture gates on this,
/// and is skipped with its reason only where recognition can't work:
/// `@Test(.enabled(if: textRecognitionWorks, "text recognition doesn't work on this machine"))`.
public let textRecognitionWorks: Bool = {
    let word = "LONGSWORD"
    let folder = FileManager.default.temporaryDirectory
        .appendingPathComponent("text-recognition-probe-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    guard (try? writeImageDeck([word], in: folder)) != nil else { return false }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    guard (try? VNImageRequestHandler(url: folder.appendingPathComponent("Deck Fronts1.jpg")).perform([request]))
            != nil else { return false }
    return (request.results ?? []).contains { observation in
        observation.topCandidates(1).first?.string.uppercased().contains(word) == true
    }
}()
