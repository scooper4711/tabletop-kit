import Foundation
import TablesideShared

/// Remembers, across launches, that a service refused the kept password (#262). Stored under `key`, in three shapes:
/// - nothing: it wasn't refused;
/// - a date: the item changed at that time was refused, and one with another date may be sent once;
/// - `true`, or anything else: refused until the user signs in or out.
///
/// Neither the password nor anything made from it is stored. A value that gets lost costs one more try.
public struct SignInRefusals: Sendable {
    private let storage: any SettingsStorage
    private let key: String

    public init(storage: any SettingsStorage, key: String) {
        self.storage = storage
        self.key = key
    }

    /// Whether the password whose item was last changed at `modified` may be sent.
    func allowsPassword(modified: Date?) -> Bool {
        switch storage.object(forKey: key) {
        case nil: true
        case let refused as Date: modified.map { $0 != refused } ?? false
        case let isRefused as Bool: !isRefused
        default: false
        }
    }

    /// Takes down a refusal. A new date buys one try: refused a second time, only the user's sign-in helps, whatever
    /// the date does afterward. So an item that something rewrites again and again isn't sent again and again.
    func recordRefusal(modified: Date?) {
        if let modified, storage.object(forKey: key) == nil {
            storage.set(modified, forKey: key)
        } else {
            storage.set(true, forKey: key)
        }
    }

    func clear() {
        storage.removeObject(forKey: key)
    }
}
