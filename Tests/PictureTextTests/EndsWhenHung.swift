import Foundation
import Testing

/// Ends the test process when a test takes longer than five minutes. When a hang blocks every thread Swift concurrency
/// shares, Testing's own time limit can't run, and neither can a timer on a global dispatch queue: this one has a
/// thread of its own.
struct EndsWhenHung: TestTrait, SuiteTrait, TestScoping {
    static let limit: TimeInterval = 300
    let isRecursive = true

    func provideScope(for test: Test, testCase: Test.Case?, performing function: @Sendable () async throws -> Void)
        async throws {
        let isDone = DispatchSemaphore(value: 0)
        let name = test.name
        Thread.detachNewThread {
            guard isDone.wait(timeout: .now() + Self.limit) == .timedOut else { return }
            fatalError("\(name) hung")
        }
        defer { isDone.signal() }
        try await function()
    }
}

extension Trait where Self == EndsWhenHung {
    static var endsWhenHung: Self { Self() }
}
