import CloudKit

/// What becomes of a save iCloud didn't take: one rule for every handler, and for an app with an engine of its own.
/// A handler that starts to settle another error adds it here, or its users are told of a refusal that isn't one.
public enum FailedSaveOutcome: Equatable, Sendable {
    /// `CKSyncEngine` sends the record again by itself.
    case retriedByEngine
    /// Nothing is wrong with the record: another one in its batch failed. `CKSyncEngine` doesn't send it again; this
    /// module's engine does, and an app with its own engine has to.
    case failedWithBatch
    /// The zone's handler deals with it in `settle(_:)`: a conflict, a record or a zone that is gone, a full iCloud.
    case settledByHandler
    /// iCloud won't take the record as it is, and sending it again at once won't change that: the user is told.
    case refused

    public init(_ code: CKError.Code) {
        switch code {
        // The errors CKSyncEngine's documentation names, and `operationCancelled`, which Apple's sample adds.
        case .notAuthenticated, .accountTemporarilyUnavailable, .networkFailure, .networkUnavailable,
             .requestRateLimited, .serviceUnavailable, .zoneBusy, .operationCancelled:
            self = .retriedByEngine
        case .batchRequestFailed:
            self = .failedWithBatch
        case .serverRecordChanged, .unknownItem, .zoneNotFound, .userDeletedZone, .quotaExceeded:
            self = .settledByHandler
        default:
            self = .refused
        }
    }
}

/// The records iCloud refused and still doesn't have, with its reasons.
struct SaveRefusals {
    private var reasons: [CKRecord.ID: String] = [:]

    /// One of the reasons, always the same one while the refusals are the same; nil when nothing is refused.
    var reason: String? { reasons.values.min() }

    /// Takes in what a send brought: what the server has now is no longer refused.
    mutating func update(with sent: SentChanges) {
        for recordID in sent.saved.map(\.recordID) + sent.gone { reasons[recordID] = nil }
        for failure in sent.failedSaves where FailedSaveOutcome(failure.error.code) == .refused {
            reasons[failure.record.recordID] = failure.error.localizedDescription
        }
    }

    /// Forgets the refusals in `zones` of records that no longer wait to be saved.
    mutating func keep(waiting: [SyncChange], in zones: [CKRecordZone.ID]) {
        reasons = reasons.filter { recordID, _ in
            !zones.contains(recordID.zoneID) || waiting.contains(.save(recordID))
        }
    }

    mutating func forget(in zones: [CKRecordZone.ID]) {
        keep(waiting: [], in: zones)
    }

    mutating func forgetAll() {
        reasons = [:]
    }
}

extension SentChanges {
    /// The saves in this send that iCloud refused for good.
    var refusedSaves: Set<SyncChange> {
        Set(failedSaves.filter { FailedSaveOutcome($0.error.code) == .refused }.map { .save($0.record.recordID) })
    }
}
