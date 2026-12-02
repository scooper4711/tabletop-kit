import Foundation
import os

/// Keeps the app running while it uses the shared library's database. The database lies in the App Group's folder,
/// and iOS ends a suspended app that still holds a lock on a file there (0xdead10cc): a write that was going on as the
/// user left the app crashed it. One activity covers all the work going on at once, and ends a moment after the last
/// is done, so that a burst of single statements shares it. It lasts only as long as iOS grants, about 30 seconds.
final class KeepAwake: @unchecked Sendable {
    /// The one every database connection uses.
    static let shared = KeepAwake()

    private let lock = NSLock()
    private var count = 0
    private var release: DispatchSemaphore?
    private let begin: (_ release: DispatchSemaphore, _ expired: @escaping @Sendable () -> Void) -> Void
    private let linger: DispatchTimeInterval
    /// Counts each time the last user leaves, so that a later end doesn't release a newer activity.
    private var generation = 0
    /// Its own queue, so that a busy global pool can't hold an activity open.
    private let timer = DispatchQueue(label: "io.github.scooper4711.tabletop-kit.KeepAwake")
    private static let log = Logger(subsystem: "io.github.scooper4711.tabletop-kit", category: "KeepAwake")

    /// - Parameters:
    ///   - begin: Starts an activity that lasts until `release` is signaled, and calls `expired` if the system ends it
    ///     first. It must return at once: it is called with a lock held, and `release` is only signaled after it
    ///     returns.
    ///   - linger: How long the activity outlasts its last user.
    init(begin: @escaping (_ release: DispatchSemaphore, _ expired: @escaping @Sendable () -> Void) -> Void
            = KeepAwake.beginActivity,
         linger: DispatchTimeInterval = .milliseconds(500)) {
        self.begin = begin
        self.linger = linger
    }

    /// Runs `body` with the app kept running.
    func during<Result>(_ body: () throws -> Result) rethrows -> Result {
        enter()
        defer { leave() }
        return try body()
    }

    /// How many are using it now.
    var users: Int { lock.withLock { count } }

    /// A Mac app isn't suspended while it holds a lock, so there it does nothing.
    static func beginActivity(_ release: DispatchSemaphore, expired: @escaping @Sendable () -> Void) {
        #if os(iOS)
        ProcessInfo.processInfo.performExpiringActivity(withReason: "Saving the shared library") { isExpired in
            // The system calls again with `isExpired` when the time is up; the work then goes on unprotected.
            log.debug("Activity \(isExpired ? "expired" : "started", privacy: .public)")
            if isExpired { expired() } else { release.wait() }
        }
        #endif
    }

    /// Whether an activity is held now, users or not.
    var isHeld: Bool { lock.withLock { release != nil } }

    private func enter() {
        lock.withLock {
            count += 1
            guard release == nil else { return }
            let semaphore = DispatchSemaphore(value: 0)
            release = semaphore
            begin(semaphore) { [weak self] in self?.expire(semaphore) }
        }
    }

    private func leave() {
        lock.withLock {
            count -= 1
            guard count < 1 else { return }
            generation += 1
            let ending = generation
            timer.asyncAfter(deadline: .now() + linger) { [weak self] in self?.end(ending) }
        }
    }

    /// Lets go of an activity the system ended, so the next use asks for a new one. On the timer's queue: `begin` is
    /// called with the lock held, so the lock can't be taken in its callback.
    private func expire(_ semaphore: DispatchSemaphore) {
        timer.async { [self] in
            lock.withLock {
                if release === semaphore { release = nil }
            }
            // The activity's first call is still waiting on it.
            semaphore.signal()
        }
    }

    /// Ends the activity, unless someone has used it since `ending`.
    private func end(_ ending: Int) {
        lock.withLock {
            guard count < 1, generation == ending else { return }
            release?.signal()
            release = nil
        }
    }
}
