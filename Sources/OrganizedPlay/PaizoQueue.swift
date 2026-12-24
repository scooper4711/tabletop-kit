import Foundation
import Synchronization

/// The one line in which an app's calls to paizo.com's Organized Play pages wait (#189): the suite's rule is one call
/// at a time, in the order they were asked for, each a short pause after the one before ended.
///
/// An app makes one queue and gives it to everything that calls those pages. It covers that app only: two apps side
/// by side are two processes, each with a queue of its own.
///
/// - **Retries stay outside.** Put `run` inside `PaizoRetries.run`, not around it, so that each retry takes a new
///   place in line and its wait holds up nobody.
/// - **A call of several steps**, such as a sign-in from the press of the button to its answer, can hold the queue
///   for all of them with one `run`. The queue doesn't pace what happens inside: a holder that calls paizo.com more
///   than once waits the pause itself between those calls. It must not use `run` in there, which would wait for
///   itself forever.
public final class PaizoQueue: Sendable {
    /// The pause between one call's end and the next call.
    public static let standardPause: Duration = .milliseconds(500)

    private let pause: Duration
    private let now: @Sendable () -> ContinuousClock.Instant
    private let sleep: @Sendable (Duration) async -> Void
    private let line = Mutex(Line())

    /// `now` and `sleep` are the time the pause is measured and waited by; tests pass ones they move by hand.
    public init(
        pause: Duration = PaizoQueue.standardPause,
        now: @escaping @Sendable () -> ContinuousClock.Instant = { ContinuousClock.now },
        sleep: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.pause = pause
        self.now = now
        self.sleep = sleep
    }

    /// Runs one call to paizo.com when its turn comes: after the calls asked for before it, and the pause.
    ///
    /// A task canceled before its call throws `CancellationError` and never makes the call. It starts no pause, since
    /// paizo.com heard nothing. A call that failed or was canceled on the way did reach out, so the pause runs from
    /// its end like any other's.
    ///
    /// `isolation` keeps this on the caller's actor, so that a caller has its place in line before it first waits.
    public func run<Value>(
        isolation: isolated (any Actor)? = #isolation,
        _ call: () async throws -> Value
    ) async throws -> Value {
        try await waitForTurn(isolation: isolation)
        await waitForPause(isolation: isolation)
        guard !Task.isCancelled else {
            letNextIn()
            throw CancellationError()
        }
        defer { finishCall() }
        return try await call()
    }

    /// Returns when the calls ahead have ended. Throws when the task is canceled first, and leaves the line.
    private func waitForTurn(isolation: isolated (any Actor)?) async throws {
        let place = UUID()
        try await withTaskCancellationHandler(operation: {
            // Named here, so that this closure too stays on the caller's actor.
            _ = isolation
            try await withCheckedThrowingContinuation { turn in
                // Under the lock, so a cancellation is seen either here or by `leaveLine`, never by neither.
                let answer: Result<Void, any Error>? = line.withLock { line in
                    guard !Task.isCancelled else { return .failure(CancellationError()) }
                    return line.join(at: place, turn) ? .success(()) : nil
                }
                if let answer { turn.resume(with: answer) }
            }
        }, onCancel: {
            leaveLine(at: place)
        }, isolation: isolation)
    }

    /// Waits for what is left of the pause since the last call ended.
    private func waitForPause(isolation: isolated (any Actor)?) async {
        guard let lastEnded = line.withLock({ $0.lastEnded }) else { return }
        let left = lastEnded + pause - now()
        if left > .zero { await sleep(left) }
    }

    /// Takes a canceled caller out of the line, unless its turn has come already.
    private func leaveLine(at place: UUID) {
        line.withLock { $0.leave(from: place) }?.resume(throwing: CancellationError())
    }

    /// Notes when the call ended, which starts the pause, and lets the next one in.
    private func finishCall() {
        let ended = now()
        line.withLock { $0.lastEnded = ended }
        letNextIn()
    }

    private func letNextIn() {
        line.withLock { $0.next() }?.resume()
    }
}

/// Who has the turn and who waits for it.
private struct Line {
    typealias Turn = CheckedContinuation<Void, any Error>

    var lastEnded: ContinuousClock.Instant?
    private var isTaken = false
    private var waiting: [(place: UUID, turn: Turn)] = []

    /// True when the turn is free and now the caller's; otherwise the caller waits at the end of the line.
    mutating func join(at place: UUID, _ turn: Turn) -> Bool {
        guard isTaken else {
            isTaken = true
            return true
        }
        waiting.append((place, turn))
        return false
    }

    /// The turn that was waiting at `place`, now out of the line.
    mutating func leave(from place: UUID) -> Turn? {
        guard let index = waiting.firstIndex(where: { $0.place == place }) else { return nil }
        return waiting.remove(at: index).turn
    }

    /// The first in line, whose turn it now is; without one, the turn is free.
    mutating func next() -> Turn? {
        guard !waiting.isEmpty else {
            isTaken = false
            return nil
        }
        return waiting.removeFirst().turn
    }
}
