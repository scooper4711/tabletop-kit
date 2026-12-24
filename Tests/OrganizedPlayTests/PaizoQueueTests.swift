import Foundation
import OrganizedPlay
import Synchronization
import Testing

/// A clock for tests: a wait only moves it on and is written down, so nothing really waits.
private final class ManualClock: Sendable {
    private let state = Mutex((instant: ContinuousClock.now, waits: [Duration]()))

    /// The waits asked for, in order.
    var waits: [Duration] { state.withLock { $0.waits } }

    func queue(pause: Duration = PaizoQueue.standardPause) -> PaizoQueue {
        PaizoQueue(pause: pause, now: { self.now }, sleep: { self.wait($0) })
    }

    /// Time passing without a wait, as while a call is under way.
    func pass(_ duration: Duration) {
        state.withLock { $0.instant += duration }
    }

    var now: ContinuousClock.Instant { state.withLock { $0.instant } }

    func wait(_ duration: Duration) {
        state.withLock {
            $0.instant += duration
            $0.waits.append(duration)
        }
    }
}

/// Holds a call open until the test lets it go.
@MainActor
private final class Gate {
    private var isOpen = false
    private var held: CheckedContinuation<Void, Never>?

    func pass() async {
        guard !isOpen else { return }
        await withCheckedContinuation { held = $0 }
    }

    func open() {
        isOpen = true
        held?.resume()
        held = nil
    }
}

private struct Stumble: Error {}

/// Lets other tasks run until `condition` holds, but not forever: a broken queue then fails the test's expectations
/// instead of hanging it.
@MainActor
private func yield(until condition: () -> Bool) async {
    for _ in 0..<100_000 where !condition() { await Task.yield() }
}

@MainActor
@Suite("paizo.com gets one call at a time, a pause apart (#189)", .timeLimit(.minutes(1)))
struct PaizoQueueTests {
    private let time = ManualClock()

    @Test("The first call goes at once; the next waits out the pause since the one before ended")
    func pausesBetweenCalls() async throws {
        let queue = time.queue()
        #expect(try await queue.run { 1 } == 1)
        #expect(time.waits.isEmpty)
        #expect(try await queue.run { 2 } == 2)
        #expect(time.waits == [.milliseconds(500)])
    }

    @Test("Only what is left of the pause is waited, and nothing once it has passed")
    func waitsOnlyWhatIsLeft() async throws {
        let queue = time.queue()
        try await queue.run {}
        time.pass(.milliseconds(200))
        try await queue.run {}
        #expect(time.waits == [.milliseconds(300)])
        time.pass(.seconds(2))
        try await queue.run {}
        #expect(time.waits == [.milliseconds(300)])
    }

    @Test("The pause counts from a call's end, however long the call took")
    func pauseCountsFromTheEnd() async throws {
        let queue = time.queue()
        try await queue.run { time.pass(.seconds(3)) }
        try await queue.run {}
        #expect(time.waits == [.milliseconds(500)])
    }

    @Test("Without a pause nothing waits")
    func unpaced() async throws {
        let queue = time.queue(pause: .zero)
        try await queue.run {}
        try await queue.run {}
        #expect(time.waits.isEmpty)
    }

    @Test("A call that fails counts as ended: the pause runs from it, and the next one gets through")
    func aFailedCallCounts() async throws {
        let queue = time.queue()
        await #expect(throws: Stumble.self) { try await queue.run { throw Stumble() } }
        #expect(try await queue.run { "next" } == "next")
        #expect(time.waits == [.milliseconds(500)])
    }

    @Test("Many calls asked for from one actor run one after the other, in the order asked")
    func oneAtATimeInOrder() async throws {
        let queue = time.queue()
        let gate = Gate()
        var asked: [Int] = []
        var log: [String] = []
        let holder = Task { try await queue.run { await gate.pass() } }
        let callers = (1...200).map { number in
            Task {
                asked.append(number)
                try await queue.run {
                    log.append("start \(number)")
                    await Task.yield()
                    log.append("end \(number)")
                }
            }
        }
        await yield { asked.count == 200 }
        gate.open()
        try await holder.value
        for caller in callers { try await caller.value }
        #expect(log == asked.flatMap { ["start \($0)", "end \($0)"] })
    }

    @Test("A caller takes its place before its actor does anything else, so the order asked for can't change")
    func placeIsTakenAtOnce() async throws {
        let queue = time.queue()
        var log: [String] = []
        let caller = Task {
            log.append("asked")
            try await queue.run { log.append("called") }
        }
        // Waits for the main actor already: it runs as soon as the caller lets go of it.
        let other = Task { log.append("other") }
        try await caller.value
        await other.value
        #expect(log == ["asked", "called", "other"])
    }
}

extension PaizoQueueTests {
    @Test("A caller canceled in line ends at once, makes no call, and holds up nobody")
    func canceledInLine() async throws {
        let queue = time.queue()
        let gate = Gate()
        var asked = 0
        var calls: [String] = []
        let holder = Task { try await queue.run { await gate.pass() } }
        var hasEnded = false
        let canceled = Task {
            defer { hasEnded = true }
            asked += 1
            try await queue.run { calls.append("canceled") }
        }
        let behind = Task {
            asked += 1
            try await queue.run { calls.append("behind") }
        }
        await yield { asked == 2 }
        canceled.cancel()
        await yield { hasEnded }
        #expect(hasEnded, "it ends while the call ahead is still under way")
        gate.open()
        await #expect(throws: CancellationError.self) { try await canceled.value }
        try await holder.value
        try await behind.value
        #expect(calls == ["behind"])
        #expect(time.waits == [.milliseconds(500)])
    }

    @Test("A task canceled before it asks makes no call, also when the turn is free")
    func canceledBeforeAsking() async throws {
        let queue = time.queue()
        var calls: [String] = []
        let canceled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await queue.run { calls.append("canceled") }
        }
        await #expect(throws: CancellationError.self) { try await canceled.value }
        try await queue.run { calls.append("next") }
        #expect(calls == ["next"])
        #expect(time.waits.isEmpty)
    }

    @Test("A task canceled before it asks doesn't wait in line either")
    func canceledBeforeAskingInLine() async throws {
        let queue = time.queue()
        let gate = Gate()
        var isHeld = false
        let holder = Task {
            try await queue.run {
                isHeld = true
                await gate.pass()
            }
        }
        await yield { isHeld }
        var hasEnded = false
        let canceled = Task {
            defer { hasEnded = true }
            withUnsafeCurrentTask { $0?.cancel() }
            try await queue.run {}
        }
        await yield { hasEnded }
        #expect(hasEnded, "it ends while the call ahead is still under way")
        gate.open()
        await #expect(throws: CancellationError.self) { try await canceled.value }
        try await holder.value
    }

    @Test("A caller canceled during its pause makes no call and starts no new pause")
    func canceledDuringThePause() async throws {
        let time = time
        // The first pause is cut short after 200 ms by its own task's cancellation, as Task.sleep would be.
        let queue = PaizoQueue(now: { time.now }, sleep: { wait in
            guard time.waits.isEmpty else { return time.wait(wait) }
            time.wait(.milliseconds(200))
            withUnsafeCurrentTask { $0?.cancel() }
        })
        var calls: [String] = []
        try await queue.run { calls.append("first") }
        let canceled = Task { try await queue.run { calls.append("canceled") } }
        await #expect(throws: CancellationError.self) { try await canceled.value }
        try await queue.run { calls.append("next") }
        #expect(calls == ["first", "next"])
        // What was left since the first call, not a new half second.
        #expect(time.waits == [.milliseconds(200), .milliseconds(300)])
    }

    @Test("A call canceled on its way counts as a call: the pause runs from its end")
    func canceledDuringItsCall() async throws {
        let queue = time.queue()
        let canceled = Task {
            try await queue.run {
                time.pass(.seconds(1))
                withUnsafeCurrentTask { $0?.cancel() }
                try Task.checkCancellation()
            }
        }
        await #expect(throws: CancellationError.self) { try await canceled.value }
        try await queue.run {}
        #expect(time.waits == [.milliseconds(500)])
    }

    @Test("Each retry takes a new place in line, behind a call asked for during its wait")
    func aRetryWaitsInLineAgain() async throws {
        let queue = time.queue()
        var log: [String] = []
        var other: Task<Void, any Error>?
        let retries = PaizoRetries(retries: 1, step: .seconds(1)) { _ in }
        try await retries.run(retrying: { $0 is Stumble }, onRetry: { _, _, _ in
            other = Task { try await queue.run { log.append("other") } }
            try? await other?.value
        }, {
            try await queue.run {
                log.append("try")
                if log.count == 1 { throw Stumble() }
            }
        })
        #expect(log == ["try", "other", "try"])
    }
}
