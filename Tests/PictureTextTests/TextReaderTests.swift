import CoreGraphics
import Foundation
import PictureText
import PictureTextTestSupport
import Testing
import Vision

@Suite(.enabled("Text recognition doesn't work on this machine") { await canReadPictures() }, .endsWhenHung)
struct TextReaderTests {
    @Test func readsEachLineWhereItIs() async throws {
        let picture = try #require(drawnPicture(of: ["Event 123456", "A. Player", "Total 137.5"]))
        let lines = try await TextReader().lines(in: picture).sorted { $0.box.minY < $1.box.minY }
        #expect(lines.map(\.text) == ["Event 123456", "A. Player", "Total 137.5"])
        #expect(lines.allSatisfy { $0.confidence > 0 && $0.confidence <= 1 })
        // Drawn from 80 of 800 pixels, on baselines 80, 180 and 280 of 400 pixels from the top.
        for (line, baseline) in zip(lines, [0.2, 0.45, 0.7]) {
            #expect(abs(line.box.minX - 0.1) < 0.02, "\(line)")
            #expect(line.box.minY < baseline && line.box.maxY > baseline - 0.02, "\(line)")
            #expect(line.box.height < 0.2, "\(line)")
        }
    }

    /// The apps read real pages with the older request until they switch, and the two have different defaults. The
    /// print is about a hundredth of the picture's height, where neither finds every line.
    @Test func readsSmallPrintAsVisionsOlderRequestDoes() async throws {
        let printed = ["XP Gained 4", "Total XP 12", "Gold 137.5", "GM 200002", "Event 123456", "A. Player"]
        let picture = try #require(drawnPicture(of: printed, height: 1600, fontSize: 16))
        let older = try await olderReading(of: picture)
        #expect(!older.isEmpty)
        #expect(try await TextReader().lines(in: picture).map(\.text) == older)
    }

    @Test func readsInTheLanguagesAskedFor() async throws {
        let picture = try #require(drawnPicture(of: ["123456-2003"]))
        let reader = TextReader(languages: [Locale.Language(identifier: "en-US")])
        #expect(try await reader.lines(in: picture).map(\.text) == ["123456-2003"])
    }

    @Test func findsNothingInAnEmptyPicture() async throws {
        let picture = try #require(drawnPicture(of: []))
        #expect(try await TextReader().lines(in: picture).isEmpty)
    }

    /// With Vision's older call this never ends (#242), and `endsWhenHung` stops it.
    @Test func moreReadsAtOnceThanThereAreThreadsAllFinish() async throws {
        let picture = try #require(drawnPicture(of: ["Event 123456"]))
        let count = ProcessInfo.processInfo.activeProcessorCount * 2
        let texts = try await withThrowingTaskGroup(of: [String].self) { group in
            for _ in 0..<count {
                group.addTask { try await TextReader().lines(in: picture).map(\.text) }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }
        #expect(texts == Array(repeating: ["Event 123456"], count: count))
    }

    @Test func aTaskCanceledDuringAReadSaysSo() async throws {
        let picture = try #require(drawnPicture(of: ["Event 123456", "A. Player", "Total 137.5"]))
        _ = try await TextReader().lines(in: picture)
        for delay in [1, 5, 10] {
            let task = Task { try await TextReader().lines(in: picture) }
            try await Task.sleep(for: .milliseconds(delay))
            task.cancel()
            // A quick machine may be done by then; whatever stops a read is a cancellation.
            guard case .failure(let error) = await task.result else { continue }
            #expect(error is CancellationError, "after \(delay) ms: \(error)")
        }
    }

    /// On a thread of its own, as the older request blocks the one it's called on.
    private func olderReading(of picture: CGImage) async throws -> [String] {
        try await withCheckedThrowingContinuation { continuation in
            Thread.detachNewThread {
                continuation.resume(with: Result {
                    let request = VNRecognizeTextRequest()
                    request.recognitionLevel = .accurate
                    request.usesLanguageCorrection = false
                    try VNImageRequestHandler(cgImage: picture).perform([request])
                    return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                })
            }
        }
    }
}

/// This needs no text to be found, so it runs on every machine.
struct TextReaderCancellationTests {
    @Test func aCanceledTaskReadsNothing() async throws {
        let picture = try #require(drawnPicture(of: ["Event 123456"]))
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await TextReader().lines(in: picture)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
