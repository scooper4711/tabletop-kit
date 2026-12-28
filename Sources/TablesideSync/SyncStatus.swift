import Foundation

/// Whether the library syncs, for an app to show (library sync R2.5).
public enum SyncStatus: Equatable, Sendable {
    /// The build names no iCloud container: the app works on this device only.
    case unsupported
    /// Nobody is signed in to iCloud, or iCloud is off for the app.
    case unavailable
    case syncing
    case upToDate
    /// The user deleted the library's iCloud data: syncing waits for `LibrarySync.resume()`.
    case paused
    /// iCloud is full: syncing carries on when there is room.
    case storageFull
    /// Syncing stopped until the app next starts, or iCloud refuses some of the changes: what to tell the user, in
    /// whole sentences.
    case failed(String)

    /// The status of an app that isn't syncing, by the container its build names: none when it has no entitlement.
    public static func withoutSync(containerIdentifier: String) -> SyncStatus {
        containerIdentifier.isEmpty ? .unsupported : .unavailable
    }
}

/// What syncing is busy with.
public enum SyncActivity: Hashable, Sendable {
    case fetching, sending, pictures
}

/// Works out the status from what syncing is doing and what is wrong, and tells those following it. The library has
/// one, and so can an app's handler with a status of its own.
public struct SyncStatusTracker: Sendable {
    private var activities: Set<SyncActivity> = []
    private var problem: SyncStatus?
    /// What to say of the changes iCloud refuses. Any other problem is shown before it, so a pause keeps its button.
    private var refusal: String?
    private var followers: [AsyncStream<SyncStatus>.Continuation] = []

    public init() {}

    /// What is wrong, when something is; otherwise whether anything is under way.
    public var status: SyncStatus {
        problem ?? refusal.map(SyncStatus.failed) ?? (activities.isEmpty ? .upToDate : .syncing)
    }

    public mutating func begin(_ activity: SyncActivity) {
        change { $0.activities.insert(activity) }
    }

    public mutating func end(_ activity: SyncActivity) {
        change { $0.activities.remove(activity) }
    }

    /// Notes what is wrong, until it is cleared. A failure stays whatever is reported after it.
    public mutating func report(_ problem: SyncStatus) {
        if case .failed = self.problem { return }
        change { $0.problem = problem }
    }

    /// Notes that `problem` is over, when it is the one reported.
    public mutating func clear(_ problem: SyncStatus) {
        guard self.problem == problem else { return }
        change { $0.problem = nil }
    }

    /// Notes what to say of the changes iCloud refuses; nil once it refuses none.
    public mutating func reportRefusal(_ sentence: String?) {
        change { $0.refusal = sentence }
    }

    /// The status now and after each change.
    public mutating func updates() -> AsyncStream<SyncStatus> {
        let (stream, continuation) = AsyncStream.makeStream(of: SyncStatus.self, bufferingPolicy: .bufferingNewest(1))
        continuation.yield(status)
        followers.append(continuation)
        return stream
    }

    private mutating func change(_ body: (inout SyncStatusTracker) -> Void) {
        let before = status
        body(&self)
        guard status != before else { return }
        followers = followers.filter { follower in
            if case .terminated = follower.yield(status) { false } else { true }
        }
    }
}
