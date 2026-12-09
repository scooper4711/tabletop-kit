import Foundation
import Vision

/// Whether Vision's text recognition works on this machine: it reads a word off a card front it has just drawn,
/// with the settings `CardNameReader` uses. On GitHub's macOS 27 virtual machines it finds nothing ("IOService
/// MatchingFailed for: AppleM2ScalerParavirtDriver"), so a test that reads text from a picture gates on this,
/// and is skipped with its reason only where recognition can't work:
/// `@Test(.enabled(if: textRecognitionWorks, "text recognition doesn't work on this machine"))`.
///
/// Keep the tests that read pictures (through `CardNameReader`, `PawnExtractor` on an image deck, or this probe) in
/// one `.serialized` suite. Each read holds a thread of Swift's concurrency pool for the whole Vision call, about
/// 20 seconds a picture where there is no GPU, and a runner with three cores has three such threads: three reads
/// at once starved every other test until the job's time ran out (Pawn Shop on GitHub's macOS 26 image).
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
