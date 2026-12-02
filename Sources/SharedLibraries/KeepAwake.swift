import Foundation

/// Keeps the app running while it uses the shared library's database. The database lies in the App Group's folder,
/// and iOS ends a suspended app that still holds a lock on a file there (0xdead10cc): a write that was going on as the
/// user left the app crashed it. One activity covers all the work going on at once, and ends when the last is done.
final class KeepAwake: @unchecked Sendable {
    /// The one every database connection uses.
    static let shared = KeepAwake()

    private let lock = NSLock()
    private var count = 0
    private var release: DispatchSemaphore?
    private let begin: (_ release: DispatchSemaphore) -> Void

    /// - Parameter begin: Starts an activity that lasts until `release` is signaled.
    init(begin: @escaping (_ release: DispatchSemaphore) -> Void = KeepAwake.beginActivity) {
        self.begin = begin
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
    static func beginActivity(_ release: DispatchSemaphore) {
        #if os(iOS)
        ProcessInfo.processInfo.performExpiringActivity(withReason: "Saving the shared library") { expired in
            // The system calls again with `expired` when the time is up; the work then goes on unprotected.
            if !expired { release.wait() }
        }
        #endif
    }

    private func enter() {
        lock.withLock {
            count += 1
            guard count == 1 else { return }
            let semaphore = DispatchSemaphore(value: 0)
            release = semaphore
            begin(semaphore)
        }
    }

    private func leave() {
        lock.withLock {
            count -= 1
            guard count < 1 else { return }
            release?.signal()
            release = nil
        }
    }
}
